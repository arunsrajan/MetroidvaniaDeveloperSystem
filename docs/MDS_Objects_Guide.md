# Metroidvania Developer System: the objects guide

Every MDS object you use to make a game, from the ones every game needs to the ones few games touch. For each one: what it is, how to add it in the Godot editor, how it's used in a game, and every property the **Inspector** shows (with its default), grouped as the Inspector groups them.

> Written from the plugin's source, MDS 3.7.0. Property descriptions come from the code's own doc comments, which Godot also shows in **Help > Search Help (F1)** and as Inspector tooltips. Where the code has none, the guide adds one for the important objects, and marks the rest *(not documented)*.

## Working with MDS in the Godot editor

1. **Enable the plugin:** Project > Project Settings > Plugins > *Metroidvania Developer System* > Enabled. It adds the **MetDevSys** dock, the input actions (`move_*`, `jump`, `attack`, `dash`, `special`, `interact`, `map`, `pause`...) and the collision layer names (1 world, 3 player, 4 enemy, 5–8 hitboxes and hurtboxes, 9 interact).
2. **Draw the world:** in the MetDevSys dock (non-linear mode), draw rooms and areas on the world map, add gates, connect them, and give gates `requires` (`dash`, `item:red_key`, `flag:x`, `boss:Name`). This is the `*.mdsworld.json` file (`MDSWorld`).
3. **Make each room's scene:** right-click a room > create its scene; its **Inspect** tab > **Write to scene** adds the `MDSGate` nodes. Paint it in the **Room view** (tiles, or freeform terrain and stamps from an asset pack, clicked one by one or laid along a drawn path; **Convert to freeform** and **Decorate freeform** do most of the work), and place objects from the **Effects** tool's *Gameplay Objects* menu, or with the Scene dock as below.
4. **Make the game scene:** Scenes > **Create game scene...** with *Include gameplay kit* builds `MDSWorldGame` with the player, the kit's hub, camera, music, minimap and every UI screen. Open it and press **F6**.
5. **Tune in the Inspector:** select a node and edit its properties. Objects that hold data (`MDSMovementConfig`, `MDSAbilityData`, `MDSItemData`, `MDSEnemyData`...) are **resources**: create them as `.tres` files and drag them onto the property that takes them, so many nodes share one.
6. **Check progression:** the MetDevSys dock's **Progress** tab shows which rooms each ability, item or flag opens, and **Issues** reports problems (an ability pickup without data, an item nothing grants, an arena without a boss).
7. **Look at the example:** `examples/gameplay_demo/` is a 12-room game using most objects below; `build_gameplay_demo.gd` builds every room in code.

**Reading the tables:** *Type* is the property's type (empty when Godot infers it from the default); a bold row is an Inspector group (a foldable section). Enum defaults read `Enum.VALUE`; the Inspector shows them as a drop-down.

## Importance ranking

Within each group the ones you need first come first. The two optional groups, MDS-SRP and MDS 2.5D, matter only if you use them.

| Rank | Object | Group | In one line |
|---|---|---|---|
| 1 | `MDSWorldGame` | Foundations | Game runtime for non-linear worlds: the counterpart of MetSys' MetSysGame, with no MetSys dependency |
| 2 | `MDSGate` | Foundations | A room transition, like Hollow Knight's TransitionPoint |
| 3 | `MDSPlayer` | Foundations | The Gameplay Kit's player: a CharacterBody2D with components (composition), in the `player` group so `MDSGate`, `MDSBench`, `MDSWorldMapView`,... |
| 4 | `MDSGameplay` | Foundations | The Gameplay Kit's hub: a child of the `MDSWorldGame` root that owns everything the kit adds to a game's progress (items, currency, equipment, story... |
| 5 | `MDSRoomCamera` | Foundations | Camera for `MDSWorldGame` rooms of any shape, driving a `Camera2D` or, when the Phantom Camera addon is installed, `PhantomCamera2D` nodes |
| 6 | `MDSMovementConfig` | Foundations | How the player moves (`MDSPlayer`): one feel profile, in px and seconds |
| 7 | `MDSCombatStats` | Foundations | Health, mana and toughness of the player, an enemy or a boss (`MDSHealth`). |
| 8 | `MDSBench` | Foundations | A bench to rest on: the save point of a room, after Hollow Knight: Silksong's benches |
| 9 | `MDSGateBarrier` | Foundations | A physical gate that stays shut until a condition is met, then opens visibly and stays open (also after saving and loading) |
| 10 | `MDSWorldMapView` | Foundations | In-game map for non-linear worlds, drawn from the same .mdsworld.json the editor uses |
| 11 | `MDSWorld` | Foundations | Non-linear world map: rooms (scenes) placed freely in world pixels and connected by Hollow Knight-style named gates |
| 12 | `MDSAbilityPickup` | Progression | An ability to pick up (the dash, the double jump...): touching it (or pressing interact at it, without `auto_collect`) grants `ability`... |
| 13 | `MDSAbilityData` | Progression | One unlockable ability of the Gameplay Kit: `id` is what `MDSWorldGame.grant_ability` stores and what gates, barriers and objectives require (`dash`... |
| 14 | `MDSPickup` | Progression | An item to pick up: a key, a consumable, a charm, a collectible (`item`, `amount`) |
| 15 | `MDSItemData` | Progression | Any pickup that is not an ability: keys, consumables, equipment (`MDSEquipmentData`), upgrades and collectibles |
| 16 | `MDSBreakable` | Progression | A wall, floor or block that breaks: solid terrain (layer 1) with an `MDSHurtbox` |
| 17 | `MDSSecretCover` | Progression | The foreground over a hidden place, which fades as the player walks in, stays open in the save and counts as a secret |
| 18 | `MDSSwitch` | Progression | A lever, a pressure plate or a crystal to strike: it sets the story flag `flag` (`MDSGameplay.set_flag`), so barriers and gates that require... |
| 19 | `MDSShortcutDoor` | Progression | A shortcut in one node: a barrier with a switch on one side, which opens only from that side and stays open |
| 20 | `MDSHealthUpgrade` | Progression | A health fragment: every `fragments_per_upgrade` of them raise maximum health by one (`MDSGameplay.raise_max_health`) |
| 21 | `MDSManaUpgrade` | Progression | A mana fragment: every `fragments_per_upgrade` of them raise maximum mana by `mana_per_upgrade` |
| 22 | `MDSSlotUpgrade` | Progression | A notch for equipment: one more slot (`MDSGameplay.equip_slots`) for charms |
| 23 | `MDSCurrencyPickup` | Progression | Currency (Hollow Knight's geo): `amount` of it, pulled to the player who comes near, never persistent |
| 24 | `MDSCheckpoint` | Progression | A checkpoint in a room of hazards: touched, it is where spikes and pits (`MDSHazard` RESPAWN, lava) send the player back to, in this room, instead of... |
| 25 | `MDSHazard` | Progression | Spikes, thorns or a pit, a saw, a laser, a fire jet, a crusher or an electric fence: an area of `size` with an `MDSHitbox` of the HAZARD team, on always, on a timer, by a story flag or from game code, with sound |
| 26 | `MDSClimbable` | Progression | A ladder or vines: with the `climb` ability, up or down while in it climbs |
| 27 | `MDSSwimZone` | Progression | Water the player is in: with the `swim` ability it swims freely, without it it sinks slowly and moves slower |
| 28 | `MDSGrapplePoint` | Progression | A ring the player's grapple hooks (`grapple` ability): the nearest one in reach and in sight when grapple is pressed pulls the player to it |
| 29 | `MDSSwingPoint` | Progression | A bar or rope the player catches in the air and swings on (`swing` ability), letting go with jump |
| 30 | `MDSRunWall` | Progression | A stretch of back wall over a pit to run along (`wall_run` ability) |
| 31 | `MDSPuzzle` | Progression | A puzzle that is solved for good and saves the game once its conditions are met |
| 32 | `MDSRisingGround` | Progression | Ground (sand, mud, a floor) that rises and sinks between set heights with a story flag |
| 33 | `MDSRewindable` | Progression | An object the player can put back as it was (`rewind` ability) |
| 34 | `MDSSequence` | Progression | Switches to use in the right order (a tune on bells or pipes, tiles, levers) |
| 35 | `MDSSequenceHint` | Progression | Plays the order of a sequence, or a part of it, to the player |
| 35a | `MDSCurrent` | Progression | Moving water or air that carries the player: a waterfall that runs up, a draught, a stream |
| 35b | `MDSPlane` | Progression | What is in only one plane of a room: two rooms in one place (`layer_shift` ability) |
| 35c | `MDSPour` | Progression | Pours from one vessel into another, as much as fits: a measuring puzzle |
| 35d | `MDSSoundEmitter` | Presentation | Sounds of one object, or of a place, with no code |
| 35e | `MDSAnchorable` | Progression | Makes an object one the player can hold still in time (`time_anchor` ability) |
| 35f | `MDSPendulum` | Progression | Swings what is under it about itself, across the screen or out toward the camera and back: a great bell, a blade, a platform |
| 35g | `MDSGong` | Progression | Struck by an attack, it stuns every enemy its ring reaches |
| 35h | `MDSAppears` | Progression | What it is under is only there while its conditions are met |
| 35i | `MDSToppling` | Progression | Something tall that comes down across the way when it is struck, and lies there as a wall and a step: a cracked column, a dead tree |
| 35j | `MDSSeesaw` | Progression | A slab on a pivot: it tips under who stands on it, and a blow or a hard landing throws what is on its other end |
| 35k | `MDSWheel` | Progression | Turns what is under it round and round; its platforms stay level and carry the player up and over |
| 35l | `MDSTippingBasin` | Progression | A basin that fills and tips, by itself or by a blow; what it held runs off as a wave |
| 35m | `MDSWave` | Progression | A wave along the floor that knocks enemies over and carries the player |
| 35n | `MDSSwingGate` | Progression | A gate between two planes: a blow swings it from the one it shuts into the other |
| 35o | `MDSTurntable` | Progression | Turns flat out of the play plane and in again on the other side, and carries the player from one gallery to the other |
| 35p | `MDSGeyser` | Progression | A column of water that shoots up when it is struck: it lifts the player and throws enemies |
| 35q | `MDSSpringboard` | Progression | A bough or board that bends and throws up who comes onto it |
| 35r | `MDSBellJar` | Progression | A glass bell on a cord: cut, it is a cage over an enemy and cover over the player |
| 35s | `MDSRoller` | Progression | Struck, it rolls over enemies, and then stands as cover |
| 36 | `MDSTimeLoop` | Progression | Someone or something stuck in the same few seconds until the player rewinds them at the right moment |
| 37 | `MDSMovingPlatform` | Progression | A platform that moves along a route of points (or a Path2D), back and forth or round, from the start, on touch or once a condition is met; the player rides it |
| 38 | `MDSCrumblingPlatform` | Progression | Shakes when stood on, breaks, and comes back after a while |
| 39 | `MDSSpring` | Progression | A spring pad that launches the player to a set height, the arc its MDSMovementConfig gives |
| 40 | `MDSElevator` | Progression | An elevator between named stops inside one room, ridden with interact, with a call switch at each stop |
| 41 | `MDSFallingPlatform` | Progression | Drops a moment after the player lands on it, and is back in its place a while later |
| 42 | `MDSTimedPlatform` | Progression | Appears and vanishes on a cycle with a phase, or follows a condition (a switch's flag) |
| 43 | `MDSConveyor` | Progression | A conveyor belt: ground that carries what stands on it |
| 44 | `MDSPlatform` | Progression | A still platform, one-way or solid; the moving, crumbling, timed and falling platforms and the elevator build on it |
| 45 | `MDSLoreTablet` | Progression | An ancient stone tablet that can be inspected by the player |
| 46 | `MDSMapPickup` | Progression | The map of an area, to pick up: it shows every room of the area on the map, dimmed until visited, and counts toward completion |
| 47 | `MDSMapStation` | Progression | A map board in the world: pressing interact at it shows the area's map and opens the pause menu on it; it can be used again |
| 48 | `MDSCorpse` | Progression | Where the player last died, holding the currency it carried (death penalty CORPSE, like Hollow Knight's shade) |
| 49 | `MDSAttackController` | Combat | The player's attacks, a child of `MDSPlayer`: they run alongside its movement (it can attack while running and jumping), each by its `MDSAttackData`... |
| 50 | `MDSAttackData` | Combat | One attack: its damage, its timing in frames at 60 fps (startup, then the hitbox is active, then recovery) and what it can follow into... |
| 51 | `MDSHealth` | Combat | Health of the player, an enemy, a boss or a breakable: a child of it |
| 52 | `MDSStatusEffect` | Combat | A status that lasts a while: poison and burn hurt every tick, slow cuts speed, freeze holds still. Put on by an attack, a hazard or code. |
| 53 | `MDSHitbox` | Combat | What hits: an Area2D with a collision shape that, while `active`, hits the `MDSHurtbox`es of the other team it overlaps with its `attack` |
| 54 | `MDSHurtbox` | Combat | Where something can be hit: an Area2D with a collision shape, on the `player_hurtbox` layer (team PLAYER) or the `enemy_hurtbox` layer (ENEMY,... |
| 55 | `MDSKnockback` | Combat | Pushes its `body` back when it is hit, and stuns it for `hitstun_time`: the player's Hurt state and enemies wait for `is_stunned` to end |
| 56 | `MDSProjectile` | Combat | A shot: spells and sub-weapons of the player (fired on `special`, costing mana), a turret's bolt |
| 57 | `MDSReturningWeapon` | Combat | A thrown blade that comes back to the player's hand, hitting on the way out and back (`throw` ability) |
| 58 | `MDSDamageNumber` | Combat | A hit's damage, floating up from the body it hurt and fading |
| 59 | `MDSEnemy` | Enemies and bosses | An enemy: a CharacterBody2D in the `enemy` group (the scanner counts it, dark rooms light it, the camera director watches it) on the `enemy` layer,... |
| 60 | `MDSEnemyData` | Enemies and bosses | An enemy's definition (`MDSEnemy`): its stats, what it drops, its currency and XP, and its bestiary entry (the pause menu's Bestiary lists the... |
| 61 | `MDSDropTable` | Enemies and bosses | Loot: each entry {item: MDSItemData (or an item id), chance: 0 to 1, min, max} is rolled on its own when an enemy dies (`roll`). |
| 62 | `MDSWalker` | Enemies and bosses | An enemy that walks: Patrol (to and fro, turning at walls and ledges), Turn, Chase (toward the player it sees, stopping at ledges), Attack (a lunge... |
| 63 | `MDSFlyer` | Enemies and bosses | An enemy that flies: Hover (bobbing about where it started), Swoop (a dive at where the player was), Return (back home), Hurt, Dead |
| 64 | `MDSCharger` | Enemies and bosses | An enemy that charges: Idle (until it sees the player), Windup (it shakes, telegraphing, for `windup_time`), Charge (straight ahead at... |
| 65 | `MDSTurret` | Enemies and bosses | An enemy fixed in place that shoots: Idle (until it sees the player), Aim (turning toward it for `aim_time`), Fire (an `MDSProjectile` at it, then... |
| 66 | `MDSAmbusher` | Enemies and bosses | An enemy that lies in wait: Hidden (in the ground, harmless and unhittable), Reveal (it bursts out when the player comes within `reveal_range`),... |
| 67 | `MDSPlayerDetector` | Enemies and bosses | An enemy's eyes: a circle of `sight_range` around it, and a line of sight through terrain (layer 1) |
| 68 | `MDSSpawner` | Enemies and bosses | Spawns waves of enemies (an arena's adds, a gauntlet): wave i brings `waves enemies, taken in turn from `enemies` (scenes of `MDSEnemy`; empty:`... |
| 69 | `MDSRoomNavigation` | Enemies and bosses | A room's navigation, built from its collision when the game runs, so flyers and walkers steer around walls to reach the player. |
| 70 | `MDSBoss` | Enemies and bosses | A boss: an `MDSEnemy` in the `boss` group, recorded by `boss_name` when defeated (`respawn` is always NEVER, and `mds_boss_name` metadata names it,... |
| 71 | `MDSBossPhase` | Enemies and bosses | A phase of a boss (`MDSBoss`): it starts when the boss's health falls to `health_threshold` of its maximum (1: from the start), plays... |
| 72 | `MDSBossArena` | Enemies and bosses | Where a boss fight happens: when the player walks into it (`size`, centred on the node), its `doors` close, the boss music starts... |
| 72a | `MDSWaveArena` | Enemies and bosses | A fight with enemies that come in waves, its doors shut until the last has fallen |
| 73 | `MDSArenaDoor` | Enemies and bosses | A door of a boss arena (`MDSBossArena`): open (no collision, its bars up) until the fight starts, shut during it, open again after |
| 74 | `MDSEnemyState` | Enemies and bosses | A state of an `MDSEnemy`'s state machine (patrol, chase, swoop, fire...) |
| 75 | `MDSMoveBoss` | Fights made of moves | A boss that fights with moves (`MDSMove`) instead of `MDSBoss`'s built-in attacks |
| 76 | `MDSMoveEnemy` | Fights made of moves | An ordinary enemy that fights with moves (`MDSMove`): it waits until it sees the player, then runs `moves` |
| 77 | `MDSMovePhase` | Fights made of moves | A phase of an `MDSMoveBoss`: `moves` runs over and over from when its health falls to `MDSBossPhase.health_threshold`, at `MDSBossPhase.speed_multiplier` |
| 78 | `MDSMove` | Fights made of moves | One thing an enemy does in a fight: a lunge, a volley, a wait |
| 79 | `MDSMoveSequence` | Fights made of moves | Its moves one after another: a triple cut, a leap into a lunge |
| 80 | `MDSMovePick` | Fights made of moves | One of its moves: at random by `MDSMove.weight`, the first that can start, or each in turn |
| 81 | `MDSMoveParallel` | Fights made of moves | Its moves all at once: a flight while it fires, a dash that leaves a trail |
| 82 | `MDSMoveRepeat` | Fights made of moves | Its move again and again: `times`, or until its `MDSMove.cancel_when` holds |
| 83 | `MDSMoveWait` | Fights made of moves | It stands still for a moment: the rest between attacks, the opening after one |
| 84 | `MDSMoveCue` | Fights made of moves | A beat of the fight with no hit in it: a screech that shakes the screen, a line of dialogue, a flag for later moves (`MDSMoveCondition.Kind.FLAG`), a signal... |
| 85 | `MDSMoveStrike` | Fights made of moves | One swing: it winds up, its hit is on for a moment, then it recovers, which is the player's opening |
| 86 | `MDSMoveDash` | Fights made of moves | It rushes in a line: a lunge, a swoop that skids along the ground, a retreat, a whirlwind that bounces off the walls |
| 87 | `MDSMoveLeap` | Fights made of moves | It jumps in an arc: at the player, straight up, to the far side |
| 88 | `MDSMoveFly` | Fights made of moves | It flies to a place: over the player, up to the ceiling, back to the middle of its area |
| 89 | `MDSMoveShoot` | Fights made of moves | It fires: a fan of shots, three in a row at where the player was, rocks falling from the ceiling after a puff of dust, bombs that bounce and go off |
| 90 | `MDSMoveZones` | Fights made of moves | Places in the arena that warn, then hurt (`MDSCombatZone`): fireworks, columns rising from the floor, a slash at the player's spot, a trail left behind it |
| 91 | `MDSMoveBeam` | Fights made of moves | A beam of light from a point: drawn faintly while it aims, then it burns along its whole length for `active` seconds |
| 92 | `MDSMoveWave` | Fights made of moves | A shockwave that runs along the floor: from its feet after a slam, one way or both, or from the arena's walls toward each other |
| 93 | `MDSMoveThrow` | Fights made of moves | It throws something that comes back (`MDSReturnShot`): a spinning blade that flies out and returns, a needle that hangs for a moment, then is pulled back to its hand |
| 94 | `MDSMoveOrbit` | Fights made of moves | Orbs that circle it, a shield that hurts to touch, then fly off: at the player, outward all around, or not at all (they fade when it is over) |
| 95 | `MDSMoveTrail` | Fights made of moves | Its move, leaving a trail behind it: flames along a dash, sparks after a leap |
| 96 | `MDSMoveWind` | Fights made of moves | A gust that pushes the player away, or a pull that drags them in, for a few seconds |
| 97 | `MDSMoveBurrow` | Fights made of moves | It digs in and hunts the player under the floor: a trail of dust follows them for `seconds`, then stops, warns, and it bursts out of the ground there with a... |
| 98 | `MDSMoveVanish` | Fights made of moves | It leaves the fight and comes back elsewhere: under the floorboards, into the void, a teleport behind the player |
| 99 | `MDSMoveGuard` | Fights made of moves | It stands on guard: hits don't land for `seconds` |
| 100 | `MDSMoveSummon` | Fights made of moves | It calls others into the fight: adds that drop from the ceiling, or a partner, a second boss the fight won't end without (`partner`) |
| 101 | `MDSMoveCondition` | Fights made of moves | A question about the fight, for `MDSMove.when` and `MDSMove.cancel_when` |
| 102 | `MDSMoveLook` | Fights made of moves | How one move looks (`MDSMove.look`): what its zones, beams, shockwaves and trails are made of (`area`: fire, ice, lava, acid...), what its shots are (`shot`... |
| 103 | `MDSFightFX` | Fights made of moves | How a fighter's moves look: which `MDSAttackFX` shader effect each kind of moment plays, and in which colors |
| 104 | `MDSCombatZone` | Fights made of moves | A place that warns, then hurts: drawn faintly for `telegraph` seconds, then its hit is on for `active_time` |
| 105 | `MDSBossShot` | Fights made of moves | A shot with more to it than `MDSProjectile`: it comes back off the walls `bounces` times, can stop and go off after `fuse` seconds into zones (`burst`), and... |
| 106 | `MDSReturnShot` | Fights made of moves | A thrown blade or needle: it flies `distance`, slows, hangs for `hang` seconds, then comes back to whoever threw it and is gone |
| 107 | `MDSFreeform` | Building rooms | Freeform terrain: a closed outline drawn with curves instead of tiles, for organic caves (rounded ledges, bulging moss walls, arches) |
| 108 | `MDSFreeformStyle` | Building rooms | Look of an `MDSFreeform` shape: a repeating fill texture, textured strips along its top edges (moss, grass...) and undersides (drips, roots), an... |
| 109 | `MDSStampSet` | Building rooms | Large sprites placed freely (not on the tile grid): moss clumps, leaf clusters, hanging moss, background bubbles, foreground silhouettes.. |
| 110 | `MDSAnimatedProp` | Building rooms | An animated object of a room: a tree swaying, a bush, a lamp flickering, a banner, looping or played as something passes through |
| 111 | `MDSSolidStamp` | Building rooms | A stamp that collides: solid ground or a one-way platform, its shape traced from the sprite's opaque pixels |
| 112 | `MDSDrawing` | Building rooms | A picture placed in a room as it is drawn: what the Room view's Trace drawing makes with "The drawing itself", or any image |
| 113 | `MDSBackdropView` | Building rooms | Draws an `MDSBackdrop` behind a room: the sky over the whole view and the planes behind the room are drawn off screen in a `SubViewport` at... |
| 114 | `MDSBackdrop` | Building rooms | The distance behind the rooms: a sky gradient and planes of art at increasing depths (`MDSBackdropLayer`), drawn by an `MDSBackdropView` |
| 115 | `MDSBackdropLayer` | Building rooms | One plane of an `MDSBackdrop`: art at a depth, scrolling at a fraction of the camera's speed, drawn smaller, hazier and greyer the farther back it is. |
| 116 | `MDSDepth25D` | Building rooms | 2.5D for flat rooms, made only of their own 2D art |
| 117 | `MDSDepthStyle` | Building rooms | How `MDSDepth25D` fakes depth: how far walls reach back, how faces are lit, how dark the view gets away from the player, shadows and floor paving |
| 118 | `MDSStyleProfile` | Building rooms | How a generated area feels: how many rooms, how big, how many loops and routes, what kind of gates, how far keys sit from their locks, how often saves come |
| 119 | `MDSNPC` | NPCs, dialogue, shops and equipment | A character to talk to |
| 120 | `MDSDialogueTrigger` | NPCs, dialogue, shops and equipment | A conversation with anything: put it on (or beside) a door, a chest, a statue, a sign, a lever, a sleeping boss, and the player talks to that |
| 121 | `MDSDialogueData` | NPCs, dialogue, shops and equipment | A conversation: its lines in order (`MDSDialogueLine`), shown by `MDSDialogueBox`. |
| 122 | `MDSDialogueLine` | NPCs, dialogue, shops and equipment | One line of a conversation (`MDSDialogueData`) |
| 123 | `MDSCutscene` | NPCs, dialogue, shops and equipment | A cutscene: its steps in order (`MDSCutsceneStep`), played by `MDSCutscenePlayer`; skippable, keeping what it leaves behind |
| 124 | `MDSCutsceneStep` | NPCs, dialogue, shops and equipment | One step of a cutscene: lock the player, move the camera, walk or move an actor, a dialogue, a wait, a flag, a branch, an animation, a sound, music, a fade, a video |
| 125 | `MDSCutscenePlayer` | NPCs, dialogue, shops and equipment | Plays an `MDSCutscene`: steps one after another or side by side, skippable, always giving the player and the camera back |
| 126 | `MDSCutsceneTrigger` | NPCs, dialogue, shops and equipment | Starts a cutscene when the player walks in or presses interact, once by default (kept in the save) |
| 127 | `MDSQuestData` | NPCs, dialogue, shops and equipment | A quest: a title, a description and steps done one after another, with rewards when the last is done |
| 128 | `MDSQuestStep` | NPCs, dialogue, shops and equipment | One step of a quest: its text, the condition that completes it and the room its map marker goes on |
| 129 | `MDSShop` | NPCs, dialogue, shops and equipment | A shopkeeper: talking to it says its `dialogue` (a greeting, if any), then opens the game's shop screen (the node in group `mds_shop_screen`, an... |
| 130 | `MDSShopInventory` | NPCs, dialogue, shops and equipment | What a shop (`MDSShop`) sells: each entry {item: MDSItemData, price (0: the item's value), stock (-1: endless), condition (an MDS condition string;... |
| 131 | `MDSEquipmentData` | NPCs, dialogue, shops and equipment | A charm: equipped while resting on a bench (`MDSGameplay.equip`), it costs `slot_cost` of the player's `MDSGameplay.equip_slots`, changes stats while... |
| 132 | `MDSItemEffect` | NPCs, dialogue, shops and equipment | What using an item does (`MDSGameplay.use_item`): override `apply` |
| 133 | `MDSHealEffect` | NPCs, dialogue, shops and equipment | Restores `amount` health (`MDSHealth.heal`). |
| 134 | `MDSCureEffect` | NPCs, dialogue, shops and equipment | Clears statuses from the one using the item: those of `ids`, or all of them (an antidote). |
| 135 | `MDSMaxHealthEffect` | NPCs, dialogue, shops and equipment | Raises maximum health by `amount` (kept in the save, see `MDSGameplay.max_health`) and fills it. |
| 136 | `MDSManaEffect` | NPCs, dialogue, shops and equipment | Restores `amount` mana, and raises maximum mana by `max_up`. |
| 137 | `MDSBuffEffect` | NPCs, dialogue, shops and equipment | For `duration` seconds, adds `amount` to a stat of the player: `damage`, `defense`, or a field of its `MDSMovementConfig` (`max_run_speed`...) |
| 138 | `MDSMapEffect` | NPCs, dialogue, shops and equipment | Shows the map of an area: on an upgrade item a shop sells, or an item used from the inventory |
| 139 | `MDSLevelCurve` | NPCs, dialogue, shops and equipment | Experience levels, with the LEVELS progression setting: reaching level n takes `base_xp * growth^(n - 2)` more XP than level n - 1, and each level... |
| 140 | `MDSTextReveal` | NPCs, dialogue, shops and equipment | How a line of dialogue comes onto the screen in an `MDSDialogueBox` |
| 141 | `MDSTextRevealLetters` | NPCs, dialogue, shops and equipment | Types the line out letter by letter (a typewriter), with a beat after punctuation. |
| 142 | `MDSTextRevealWords` | NPCs, dialogue, shops and equipment | Shows the line a word at a time, with a beat after the words that end in punctuation |
| 143 | `MDSHud` | Game UI (the Gameplay Kit's screens) | The heads-up display, in the game's UI layer: the player's health as marks, one a point, or as a bar (`health_look`), its mana as a bar, its currency (and level, with LEVELS progression) top... |
| 144 | `MDSToast` | Game UI (the Gameplay Kit's screens) | Short notices at the top of the screen, one after another: what the kit announces (`MDSGameplay.notice`: an item picked up, "Requires Dash" when a... |
| 145 | `MDSAbilityPopup` | Game UI (the Gameplay Kit's screens) | Shown when the player gains an ability (`MDSGameplay` calls `show_ability`): its icon, its name, what it does and the key or button of its input... |
| 146 | `MDSPauseMenu` | Game UI (the Gameplay Kit's screens) | The pause menu: `pause` (Esc, Start) opens it and closes it, `map` (Tab, Back) opens it on the map |
| 147 | `MDSMapPinEditor` | Game UI (the Gameplay Kit's screens) | A box to write a pin of the player's own on the map: its title, a short description and its kind (`kinds`: a flag, a note, a danger...) |
| 148 | `MDSDialogueBox` | Game UI (the Gameplay Kit's screens) | Shows a conversation (`MDSDialogueData`) at the bottom of the screen: the speaker's name and portrait, the text coming in, and the line's choices as... |
| 149 | `MDSShopScreen` | Game UI (the Gameplay Kit's screens) | The screen an `MDSShop` opens (it finds it in group `mds_shop_screen`): what is on sale with prices and stock, the item's description, the currency... |
| 150 | `MDSInventoryScreen` | Game UI (the Gameplay Kit's screens) | The pause menu's Inventory tab: the items carried by category (keys, consumables, upgrades, collectibles; equipment has its own tab), with the... |
| 151 | `MDSEquipmentScreen` | Game UI (the Gameplay Kit's screens) | The pause menu's Equipment tab: the charms owned with their slot costs, the ones worn marked, the slots used, and the focused charm's effects |
| 152 | `MDSOptionsMenu` | Game UI (the Gameplay Kit's screens) | The options (the pause menu's Options tab, and the title screen's): a volume per audio bus, the window, accessibility (game speed 50 to 100%, assist... |
| 153 | `MDSTitleScreen` | Game UI (the Gameplay Kit's screens) | The title and save slot selection screen: Continue or New game for 3 slots, via `MDSWorldGame.has_save_game`, `MDSWorldGame.read_save_game`,... |
| 154 | `MDSGameplayScreen` | Game UI (the Gameplay Kit's screens) | The base of the kit's screens that take over the game (pause menu, dialogue, shop, title): it covers the screen, pauses the game while open... |
| 155 | `MDSAreaTitle` | Game UI (the Gameplay Kit's screens) | An area's name, faded in near the top of the screen when the player enters the area (the way Hollow Knight and Silksong title their areas), held, and... |
| 156 | `MDSObjectiveBanner` | Game UI (the Gameplay Kit's screens) | A banner with the area's objective (`areas[name].objective` in the world file), shown when the player arrives in an area whose objective isn't done,... |
| 157 | `MDSCharacterAnimations` | Presentation | The art of a player, an enemy or a boss: spritesheets and an animation for each state and move |
| 158 | `MDSAnimationClip` | Presentation | One animation of an `MDSCharacterAnimations`: what it is for (`key`) and its frames, from a spritesheet, frames picked one by one (`custom_frames`: from any... |
| 159 | `MDSAnimationFrame` | Presentation | One frame of an `MDSAnimationClip` picked by itself (`MDSAnimationClip.custom_frames`): a cell of a spritesheet, a picture of its own, or part of one (an... |
| 160 | `MDSSpriteSheet` | Presentation | A picture of animation frames in a grid, and how it is cut |
| 161 | `MDSCameraDirector` | Presentation | Borrows an `MDSRoomCamera`'s camera for a moment when a fight needs framing, then gives it back exactly where the room's own camera would be |
| 162 | `MDSMusic` | Presentation | Exploration music per area for an `MDSWorldGame`: each area's `music` (a stream path in the world file) loops at its `music_volume_db`, and changing... |
| 163 | `MDSSfx` | Presentation | Plays the game's sound effects from an `MDSSoundBank`, hearing the kit by itself: jumps, landings, steps, attacks, hits, pickups, doors, menus... |
| 164 | `MDSSoundBank` | Presentation | The game's sound effects by name (`player_jump`, `enemy_hurt`, `ui_confirm`...): every default event, silent until it has a stream |
| 165 | `MDSSoundEvent` | Presentation | One sound the game can play: streams picked at random, volume, a pitch range, its bus, where it sounds from, a cooldown and a voice limit |
| 166 | `MDSLevelOverview` | Presentation | A pull-back over the level: pictures of the rooms around the live one (`MDSRoomPictures`), each in its real place on the world map, while the camera... |
| 167 | `MDSRoomPictures` | Presentation | Pictures of rooms, made before they are needed: an `MDSLevelOverview` (a death screen that pulls back over the level, a map preview) shows pictures... |
| 168 | `MDSRoomDresser` | Presentation | Fits props to the floor and declutters rooms as they load (`MDSRoomDressing`), for rooms that are generated or dressed at runtime |
| 169 | `MDSEnvironmentEffect` | Environment effects | Base of the environment effects: weather (`MDSDustStorm`, `MDSRain`, `MDSSnowfall`, `MDSLightning`, `MDSFog`), hazards (`MDSSteamVent`, `MDSLava`)... |
| 170 | `MDSLava` | Environment effects | A pool of lava (or acid, or cursed ooze): a heaving surface with a bright skin, molten flow with crust plates drifting on it, bubbles bursting, a... |
| 171 | `MDSLavaFall` | Environment effects | Lava falls: molten rock pouring straight down over a ledge, slow and thick, with straight sides (the flow never curves) |
| 172 | `MDSSteamVent` | Environment effects | A vent forcing out hot steam under pressure: thin wisps curl out of it, its mouth glows as a warning, then a jet blasts out (white-hot at the vent,... |
| 173 | `MDSRockfall` | Environment effects | Falling rocks: stones break off at the top of the rectangle (put it under a ceiling) and drop, tumbling, to crash on the ground in a puff of dust and... |
| 174 | `MDSWater` | Environment effects | A pool or a flooded passage: a rolling surface with a bright line along it, what is behind showing through, bent and tinted deeper toward the bottom,... |
| 175 | `MDSWaterfall` | Environment effects | A waterfall: a sheet of water pouring straight down the rectangle, with straight sides and straight streaks racing along it (the flow never curves),... |
| 176 | `MDSHotWaterfall` | Environment effects | Hot water falls: scalding mineral water pouring straight down the rectangle, milky and pale where it runs thick, with a warm glow deep in it,... |
| 177 | `MDSRain` | Environment effects | Rain: streaks at three depths falling at an angle, splashes along the bottom of the rectangle (put it on the ground) and a low mist |
| 178 | `MDSSnowfall` | Environment effects | Snowfall: soft flakes at four depths drifting down, swaying, carried by the wind |
| 179 | `MDSFog` | Environment effects | Drifting fog or mist: warped banks rolling slowly sideways, over the whole rectangle or hugging its bottom (`ground`: marsh mist, cave floor haze) |
| 180 | `MDSDustStorm` | Environment effects | A dust storm blowing from one side: banks of dust billowing past in gusts, wisps racing ahead of them, dark grit and pale motes driven along (the... |
| 181 | `MDSLightning` | Environment effects | Lightning: every few seconds a forked bolt cracks down through the sky (behind the terrain), the whole rectangle flashes and flickers, and the... |
| 182 | `MDSLightShafts` | Environment effects | Shafts of light slanting down from openings above (god rays), shimmering slowly, with dust motes drifting in them |
| 183 | `MDSFallingLeaves` | Environment effects | Leaves or petals drifting down: each tumbles as it falls, showing its paler back, swaying on the breeze |
| 184 | `MDSFireflies` | Environment effects | Fireflies, glowing spores or glitter: motes wandering on slow loops, pulsing on and off |
| 185 | `MDSWisps` | Environment effects | Will-o'-wisps, like the Wisp Thicket's in Silksong: ghostly flames drifting on slow, looping paths, a flickering tongue of fire trailing behind each... |
| 186 | `MDSEmbers` | Environment effects | Embers rising from fires below, wobbling and flickering out as they cool (a volcano, a burning village, a forge), or ash and soot drifting down |
| 187 | `MDSGnatSwarm` | Environment effects | A gnat swarm, like Bilewater's in Silksong: clouds of tiny gnats buzzing around swarm centres that drift about, wings catching the light |
| 188 | `MDSHeatHaze` | Environment effects | Heat haze: everything drawn behind the rectangle shimmers, rippling upward, strongest low down |
| 189 | `MDSIncenseSmoke` | Environment effects | Incense smoke, like the Citadel's choral chambers in Silksong: ribbons of smoke curling up from censers along the rectangle's bottom edge (put it on... |
| 190 | `MDSForgeSparks` | Environment effects | Forge sparks, like the Deep Docks' in Silksong: sparks spraying from a `source` (a forge, a grinding wheel, a cut chain; the middle of the top edge... |
| 191 | `MDSDrips` | Environment effects | Dripping water, like the Wormways' and the Deep Docks' in Silksong: drops gathering under the rectangle's top edge (a ceiling), swelling, falling and... |
| 192 | `MDSHangingMoss` | Environment effects | Hanging moss and vines, like Greymoor's and the Moss Grotto's in Silksong: leafy strands hanging from the rectangle's top edge (put it under a... |
| 193 | `MDSSwayingGrass` | Environment effects | Swaying grass, like the meadows of Silksong's Far Fields and Hollow Knight's Greenpath: blades along the rectangle's bottom edge (put it on the... |
| 194 | `MDSCobwebs` | Environment effects | Cobwebs, like the Weavenest's and Shellwood's in Silksong: spider webs strung across the rectangle's corners (and a whole one in its middle if you... |
| 195 | `MDSSilkThreads` | Environment effects | Silk threads, like the Weavenest's in Silksong: strands of silk drifting and turning slowly in the air, light running along them, and threads hanging... |
| 196 | `MDSVoidTendrils` | Environment effects | Void tendrils, like the Abyss's in Silksong and Hollow Knight: tendrils of black void rising from the rectangle's bottom edge (put it on the floor)... |
| 197 | `MDSParallaxBackground` | Environment effects | A parallax background: layers behind the room, each moving at its own share of the camera's speed (`MDSParallaxLayer.scroll_scale`), the far ones... |
| 198 | `MDSParallaxLayer` | Environment effects | One layer of an `MDSParallaxBackground`: a sky, a silhouette drawn by a shader (mountains, hills, a forest, a city, ruins, cave rock, dunes), clouds,... |
| 199 | `MDSAnimatedBackground` | Environment effects | An animated background drawn by a shader: soft, out of focus, as if far behind the room and seen through a lens |
| 200 | `MDSMachineryBackground` | Environment effects | A background of giant machinery, soft and out of focus as if far behind the room: one kind of machine at a time (`machine`), several of them at... |
| 201 | `MDSCreatures` | Environment effects | A background of living things, made for boss rooms: one kind of creature at a time, many of them, each glowing and carrying its own light, which... |
| 202 | `MDSPipeline` | MDS-SRP | MDS-SRP's 2D render pipeline: runs an `MDSPipelineAsset` (a "Look") on the game's picture |
| 203 | `MDSPipelineAsset` | MDS-SRP | A "Look": which render layers exist and which passes run on them, in order (the URP asset of MDS-SRP) |
| 204 | `MDSLookVolume` | MDS-SRP | Changes some settings of the running Look near a place, blending them in as the camera comes close: a warm clearing in a cold wood, mist over a marsh, a dark... |
| 205 | `MDSLookOverride` | MDS-SRP | A few settings of a Look to change, without making a whole new Look: a warmer tint in a clearing, thicker fog in a marsh, a darker ambient at night |
| 206 | `MDSLookBlendByFlag` | MDS-SRP | Blends an `MDSLookOverride` into the running Look by a Gameplay Kit flag: a region whose colors come back once you heal it (`override` "restored" while the... |
| 207 | `MDSPipelineZone` | MDS-SRP | Swaps the running `MDSPipeline`'s Look while the player is inside (like a Unity Volume): a glowing grotto inside a dark cave, a hot vent's haze |
| 208 | `MDSGlow` | MDS-SRP | Makes the object it is under glow, part by part, through the running `MDSPipeline`: the player's eyes and a soft halo around them, an enemy's markings, a... |
| 209 | `MDSGlowProfile` | MDS-SRP | How an `MDSGlow` makes one object glow: which parts shine and how strongly (the core), the soft halo around its outline (the aura), a slow pulse, and the light... |
| 210 | `MDSNormalMap` | MDS-SRP | Gives the object it is under a shape for the lights of an `MDSLightPass` with `MDSLightPass.normal_mapping`: lamps light the side that faces them and leave the... |
| 211 | `MDSLight` | MDS-SRP | A soft round light for MDS-SRP's 2D lighting (`MDSLightPass`): it brightens what is around it in the Look's ambient light, the glow of a lantern, a glowing... |
| 212 | `MDSLightShape` | MDS-SRP | Light of any shape for MDS-SRP's 2D lighting: a beam through a window, light pooling under a lamp, a glowing crack |
| 213 | `MDSLightSensitive` | MDS-SRP | Light as a game mechanic: tells when `MDSLight`s light its spot, and can show or hide a node with it |
| 214 | `MDSGodRaySource` | MDS-SRP | Place at a light (the sun, a lantern, a glowing seed): the `MDSPipeline` sends up to `MAX` of them (directional ones first, then the nearest the screen's... |
| 215 | `MDSDepthLayer` | MDS-SRP | A parallax layer with depth fog: the farther it is (`depth` 0 near, 1 far), the more it fades into the fog color and the greyer it gets, the way distance looks... |
| 216 | `MDSWaterSurface` | MDS-SRP | Water an `MDSWaterPass` draws: the world mirrored in its surface, bent and tinted below it (deeper is darker; `clarity` is how far you see), a bright line... |
| 217 | `MDSDistortionMask` | MDS-SRP | Bends what is behind it through the running `MDSPipeline` (its `MDSDistortionPass`): heat rising over lava, water, or a shockwave ring (`pulse`) |
| 218 | `MDSDustMotes` | MDS-SRP | Dust hanging in the air that only shows where light falls on it: motes drifting through a light shaft or around a lantern sparkle, the rest stay dark |
| 219 | `MDSScreenEffectsHooks` | MDS-SRP | Plays `MDSScreenEffects` from the Gameplay Kit's events, without code: a red pulse when the player loses health, a heartbeat at low health, grey on death, an... |
| 220 | `MDSLayerDef` | MDS-SRP | One render layer of an `MDSPipelineAsset`: a SubViewport that shares the game's World2D and draws only the CanvasItems on its `cull_mask` (see `MDSRenderLayers`) |
| 221 | `MDSRenderPass` | MDS-SRP | Base of every MDS-SRP effect |
| 222 | `MDSLightPass` | MDS-SRP | 2D lighting: the world in the Look's ambient light (`MDSPipelineAsset.ambient_color` x `MDSPipelineAsset.ambient_level`: white at 1 is the art as painted; low... |
| 223 | `MDSRimLightPass` | MDS-SRP | Rim light: a bright line along the edges of the player, enemies and NPCs (the Actor render layer, bit 9) on the side the light comes from, so characters stand... |
| 224 | `MDSBloomPass` | MDS-SRP | Glow around bright or emissive things, tight (Classic) or soft and wide (Wide) |
| 225 | `MDSGodRayPass` | MDS-SRP | Light shafts through foliage: the emissive layer streaked away from lights |
| 226 | `MDSAtmospherePass` | MDS-SRP | The air between the camera and the world: height fog that lies low and thins upward, drifts with the wind and glows around lights (it catches the bloom and the... |
| 227 | `MDSDepthCompositePass` | MDS-SRP | Depth of field for a layered 2D world |
| 228 | `MDSWaterPass` | MDS-SRP | Draws the `MDSWaterSurface`s on the screen (up to `MDSWaterSurface.MAX`): reflection, refraction, depth tint, caustics, ripples and a glowing surface line |
| 229 | `MDSDistortionPass` | MDS-SRP | Bends the picture by the distortion layer (heat haze, water, shockwaves): sprites on visibility layer 3 draw a direction map there (red and green: the x and y... |
| 230 | `MDSExposurePass` | MDS-SRP | Eye adaptation: measures how bright the picture is (the centre counts most) and brings the exposure toward `key` over time, like eyes getting used to a dark... |
| 231 | `MDSLensFlarePass` | MDS-SRP | Lens flare: ghosts of what glows mirrored through the screen's centre, and a halo ring, with colored fringes |
| 232 | `MDSGradePass` | MDS-SRP | Color grading, the film look: tonemapping, exposure, contrast, saturation, tint, a vignette, a color lookup table (LUT), film grain and lens color split |
| 233 | `MDSOutlinePass` | MDS-SRP | Draws a line around everything on the outline render layer (bit 4): the player, enemies and pickups stand out from busy backgrounds, a storybook or cel-shaded look |
| 234 | `MDSPixelatePass` | MDS-SRP | Shows the finished picture in big square pixels: a low-resolution look over any art, or a retro filter |
| 235 | `MDSPosterizePass` | MDS-SRP | Fewer colors: each channel cut to `levels` steps, or every pixel turned into the nearest color of a `palette`, with ordered dithering between colors |
| 236 | `MDSCRTPass` | MDS-SRP | An old TV: a curved screen, scanlines, a phosphor mask, darker corners and a faint flicker |
| 237 | `MDS25DView` | MDS 2.5D | Shows an MDS game in 2.5D: the 2D game runs as it always does (movement, collision, combat, rooms, gates, the room camera), and a 3D world is drawn under it... |
| 238 | `MDS25DModel` | MDS 2.5D | A 3D look for a 2D character |
| 239 | `MDS25DAttachment` | MDS 2.5D | Something held or worn by an `MDS25DModel`: a sword in the hand, a lantern on the hip, a hat |
| 240 | `MDS25DObject` | MDS 2.5D | A 3D look for an MDS gameplay object, under it: pickups (a spinning gem, a coin, a heart, a glowing orb for an ability), benches, checkpoints, map boards... |
| 241 | `MDS25DProp` | MDS 2.5D | A 3D prop placed in a 2D room: a tree, a rock, a crystal, your own 3D scene |
| 242 | `MDS25DPath` | MDS 2.5D | A depth path for MDS 2.5D: put one in a room and the room's play plane bends in 3D where you say, so a corridor turns into the screen (or out of it) while the... |
| 243 | `MDS25DClipBodies` | MDS 2.5D | Moves 2D bodies by a clip of the room's own 3D scene (`scene_3d`): moving platforms, saws, rolling or swinging blades, crushers and pop-up spikes animated in Blender |
| 244 | `MDS25DRoomStyle` | MDS 2.5D | How `MDS25DRoomBuilder` turns a flat room into 3D: how deep the solid ground is, the wall behind the room and the colors used where the room's own art gives none |
| 245 | `MDS25DRoomKit` | MDS 2.5D | A kit of 3D pieces that dresses every room built from its collision, so rooms look built from stone rather than plain blocks: the ground gets sandstone edges... |
| 246 | `MDS25DArtStyle` | MDS 2.5D | One look for everything MDS 2.5D draws in 3D, so built-in shapes, your models and the rooms built from collision all match: flat toon bands of light, and an outline |
| 247 | `MDS25DCamera` | MDS 2.5D | A Camera3D that sees exactly what the 2D camera of its viewport sees |
| 248 | `MDS25DFigure` | MDS 2.5D | The built-in 3D figure of `MDS25DModel`: a jointed body (hips, torso, head, two arms, two legs) posed from an MDS state each frame, so a character can be seen... |
| 249 | `MDS25DCreature` | MDS 2.5D | The built-in 3D enemies of `MDS25DModel`: one for each built-in enemy look (`MDSEnemy.Look`: crawler, bat, turret, beetle, worm, knight) and one for bosses, in... |
| 250 | `MDSStateMachine` | The player's insides | A finite state machine shared by the player, enemies and bosses: its `MDSState` children are the states, by name |
| 251 | `MDSState` | The player's insides | A state of an `MDSStateMachine`: a child of it, named after the state ("Idle", "Dash") |
| 252 | `MDSPlayerState` | The player's insides | A state of `MDSPlayer`'s state machine |
| 253 | `MDSInputBuffer` | The player's insides | Remembers presses for a moment, so a jump pressed just before landing still jumps, and a dash or an attack pressed during another move still happens... |
| 254 | `MDSPlayerVisual` | The player's insides | The player's placeholder look: a small cloaked figure drawn in code (no art needed), facing the way it moves, squashed when crouching or sliding,... |
| 255 | `MDSPlayerPowers` | The player's insides | The player's shadow return and slowed time (`shadow` and `slow_time` abilities) |
| 256 | `MDSPlayerShadow` | The player's insides | The shadow the `shadow` power leaves: a faded copy of the player to come back to |
| 257 | `MDSGameplayDebug` | The player's insides | Runtime debug hotkeys (debug builds only, when project setting debug_keys is true): F1: overlay (state names, hitboxes, velocity) F2: grant all... |

## 1. Foundations: every MDS game has these

The game root, the doors between rooms, the player, the Gameplay Kit's hub, the camera and how the player moves. Get these right first.

### 1. `MDSWorldGame`

**Is a:** `MDSWorldGame` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_world_game.gd`

Game runtime for non-linear worlds: the counterpart of MetSys' MetSysGame, with no MetSys dependency. Reads the same .mdsworld.json the MetDevSys panel edits.

Use it as the root of your game scene (or extend it): What it does:
- Loads one room scene at a time, placed at its world position (so world coordinates are the same in every room and on the map), like Hollow Knight.
- Follows `MDSGate` transitions: entering a gate (or pressing Interact at a door) loads the target room and puts the player at the entry gate. Gate and link requirements from the map can be enforced; map links can be fast-travel pairs; a gate can play a cinematic between rooms.
- Optionally switches rooms without gates when the player walks into a touching room.
- Dresses each room as it loads: 2.5D (`MDSDepth25D`), the area's backdrop (`MDSBackdropView`), the area's weather (rain, dust storms, snow... see `MDSEnvironment`), darkness with lights around the player and enemies.
- Tracks visited rooms, the current area, abilities, collected objects, defeated enemies and bosses, and area objectives, with `get_save_data` / `set_save_data`. An exploration file keeps the map explored (and the save points found) even when the game isn't saved, so a restarted game shows the map as far as the player got.
- Markers on the map (`add_map_marker`): a boss room, a locked door, a key, a quest's target, the player's own pins (placed on the pause menu's map), each with a title and a description; kept like the explored map and shown on every map of the game.
- Saves the game at save points, like Hollow Knight's benches: `save_game` writes `save_file` (an `MDSBench` calls it when the player rests on it) and records the bench as the place to come back to (`return_to_save_point`, after dying). A game started again continues from that save (`load_on_start`); `new_game` starts over.
- Carries followers (the `carry_over_group`) through gates with the player.
- Works with the panel's "Play from here" (`mds_play_from`).

**Add it in Godot:** The **root of your game scene**: Scenes > **Create game scene...** (MetDevSys dock) builds it with everything under it; by hand, Scene > New Scene > **Other Node** > search `MDSWorldGame`, then add the player, camera and UI.

**Use it in your game:** Make it the **root of your game scene** (Scenes > Create game scene builds the whole tree for you). Set `world_file` to your `.mdsworld.json`, assign `player`, `camera`, `map_view` and `room_camera`, and press F6. It loads the start room (or continues a save), moves the player through gates, saves at benches and keeps the explored map. Your own code talks to it: `grant_ability()`, `has_ability()`, `load_room()`, `save_game()`, `add_map_marker()`, and its signals (`room_changed`, `area_changed`, `ability_gained`, `transition_blocked`...). Turn `enforce_requirements` on to refuse gates whose map `requires` aren't met.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `world_file` | String (file) | `""` | The world file (`*.mdsworld.json`) to play. Empty: the project setting `metroidvania_developer_system/world_file`. |
| `starting_room` | String | `""` | Room id (as on the map) loaded when the game starts without save data. |
| `starting_gate` | String | `""` | Gate the player starts at in the starting room (empty: the room's first save point or its middle). |
| `player` | Node2D |  | The player node (a CharacterBody2D in the `player` group). Empty: the first node of the game in group `player`. |
| `camera` | Camera2D |  | The Camera2D (under the player). Empty: a Camera2D found under the player. |
| `map_view` | MDSWorldMapView |  | The minimap (`MDSWorldMapView`) the game keeps up to date. |
| `room_camera` | MDSRoomCamera |  | Camera controller for irregular rooms and room transitions. Empty: an MDSRoomCamera child if there is one, else the Camera2D is limited to the room's bounding box. |
| `enforce_requirements` | bool | `false` | Refuse gate transitions whose map requirements the player lacks. |
| `seamless_rooms` | bool | `false` | Load the neighboring room when the player walks into it, without a gate. |
| `stream_rooms` | bool | `false` | Open world: the rooms around the player stay loaded, in place beside the room it is in (those on its layer within `stream_margin` of it), loaded in the background as it goes. The camera looks across them, walking into one makes it the current room where it is, with nothing reloaded and the player going on as it was, and gates at a side shared with one are simply walked through. Implies `seamless_rooms`. Lock a passage between such rooms with an `MDSGateBarrier` (a door the player can't walk through): a gate's requirements only stop gate transitions. |
| `stream_margin` | float | `640.0` | How far (px) past the current room's rectangles `stream_rooms` keeps rooms loaded. At least half the view, so the camera never shows a room before it has loaded. |
| `preload_gate_rooms` | bool | `true` | The rooms the current room's gates lead to are loaded in the background as soon as it is entered, so going through a gate finds the next room loaded and changes at once, with no wait. |
| `fade_time` | float | `0.2` | Fade to black between rooms (seconds, 0 = instant). With a room camera, its transition settings are used instead. |
| `gate_cooldown` | float | `0.35` | Ignores gates briefly after arriving, so the player can't bounce straight back. |
| `keep_momentum` | bool | `true` | Keep the player's velocity through gates, like Hollow Knight: a run or a jump carries into the next room. Off: the player arrives standing still. |
| `up_exit_speed` | float | `650.0` | Coming up through a gate in the floor of the next room ("bot" gates), the player gets at least this upward speed (px/s), so it clears the hole and can land beside it instead of falling straight back. 0 = off. |
| `land_beside_holes` | bool | `true` | Coming up through a gate in the floor of the next room, the player is set down at the rim of the hole, on the nearest floor beside it (within reach of `up_exit_speed`'s hop), as Hollow Knight does: else, with nothing pushing it sideways, it would fall straight back through the hole. Rooms with no floor beside the hole keep the player over it. |
| `remove_room_players` | bool | `true` | Room scenes may contain a player of their own, to test them on their own (F6). It is removed when the room is loaded into the game, which has the real player. |
| `room_navigation` | bool | `true` | Give each room with enemies or spawners a navigation built from its collision when it loads (`MDSRoomNavigation`), so enemies steer around walls. A room with its own keeps it. |
| **Presentation** | | | |
| `depth_25d` | int (enum) | `0` | 2.5D in every room (`MDSDepth25D`): as the world settings say (`depth_25d`), always, or never. A room that has its own MDSDepth25D keeps it. |
| `depth_style` | MDSDepthStyle |  | Style of the 2.5D. Empty: the world setting `depth_style` (a .tres), else the defaults. |
| `brightness` | float (range) | `0.0` | How bright the rooms are drawn: 1 as they are, more brighter, less dimmer (the HUD and the backdrop aren't touched). 0: the world setting `brightness` (World settings > Brightness), else 1. |
| `backdrop_view` | MDSBackdropView |  | Draws the distance behind the rooms: the `MDSBackdrop` of the room (`rooms[id].backdrop` in the world file), else of its area (`areas[name].backdrop`), else the world's (`settings.backdrop`). Empty: made when a backdrop is needed. |
| `room_darkness` | bool | `true` | Dim dark rooms (`darkness` of the room or its area, see `get_darkness`). |
| `room_weather` | bool | `true` | Add each room's weather as it loads: the room's (`rooms[id].weather`), else its area's (`areas[name].weather`), else the world's (`settings.weather`), sized to the room (see `MDSEnvironment`). |
| `room_parallax` | bool | `true` | Add each room's parallax background as it loads: the room's (`rooms[id].parallax`), else its area's, else the world's (`settings.parallax`), see `MDSParallaxBackground`. |
| `room_background` | bool | `true` | Add each room's animated background as it loads: the room's (`rooms[id].background`); in a boss room its area's or the world's `boss_background`; else its area's, else the world's (`settings.background`), see `MDSAnimatedBackground`. |
| `clip_effects_to_cave` | bool | `true` | Draw each room's effects (its weather, backgrounds and the effects placed in it) only in the cave's open air: inside the room's shape and off its Terrain tiles (see `MDSCaveMask`). Effects with `MDSEnvironmentEffect.clip_to_cave` off are left whole. |
| `light_groups` | PackedStringArray | `["player", "enemy", "lantern"]` | Nodes in these groups carry a soft light in dark rooms (the player, enemies, lanterns). The world setting `light_groups` replaces the list. |
| `render_pipeline` | MDSPipeline |  | The render pipeline (MDS-SRP) the rooms' Looks run on. Unassigned: the scene's MDSPipeline, else one is added when a room has a Look. |
| `room_look` | bool | `true` | Swap the pipeline's Look as the player arrives in a room: the room's (`rooms[id].look`), else its area's (`areas[name].look`), else the world's (`settings.look`); a ready-made Look id or an MDSPipelineAsset .tres, "none" for no pipeline. The world setting `render_quality` (low, medium, high, ultra, auto) sets its quality. |
| **Persistence** | | | |
| `save_file` | String | `"user://mds_save.json"` | Where `save_game` writes the game, as JSON (resting on a bench saves there). Empty: no save file (`get_save_data` still gives the data, to save it your own way). |
| `load_on_start` | bool | `true` | When the game starts, continue from `save_file` if there is one (at the bench it was saved at), else start a new game in `starting_room`. "Play from here" and a save your own code loads first win. |
| `exploration_file` | String | `"user://mds_exploration.json"` | A file of its own that keeps the visited rooms, the map's reveal, the save points found and the room the player is in, written as each room is entered: dying or quitting without saving never forgets the map, and a restarted game shows it as far as the player got. The editor's World map shows it too (Show on map > Explored in the last playtest, see `read_exploration`). It also counts the deaths and the time in each room (`room_deaths`, `room_seconds`), which the World map's Playtest colours show. Empty: off. |
| `carry_over_group` | StringName | `&"carry_over"` | Nodes in this group that are near the gate the player leaves through (a guard giving chase) come along into the next room, and stay where they end up. |
| `carry_over_distance` | float | `400.0` | How close (px) to the exit gate a node of the carry-over group must be to come along. |

**Signals** (Node dock > Signals, to connect): `room_loaded(room_id: String)`, `room_changed(from_room: String, to_room: String)`, `area_changed(from_area: String, to_area: String)`, `transition_blocked(transition: Dictionary, missing: PackedStringArray)`, `ability_gained(ability: String)`, `objective_completed(area: String)`, `game_saved(save_point: Node)`, `game_loaded`, `defeated(id: String, boss: String)`, `map_pin_added(id: String)`, `map_pin_removed(id: String)`, `room_streamed(room_id: String)`, `room_placed(room_id: String)`, `area_mapped(area: String)`, `completion_changed`

### 2. `MDSGate`

**Is a:** `MDSGate` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_gate.gd`

A room transition, like Hollow Knight's TransitionPoint.

Put one per exit in a room scene and name it like the gate on the world map (`left1`, `right1`, `top1`, `bot1`, `door1`...). When the player enters it, `player_entered` reports where to go, read from the `.mdsworld.json` file, so connections are edited on the map instead of in every scene:
- `mode` INTERACT makes a door: it waits for the Interact action and shows a prompt with where it leads.
- `link` makes it one end of a map link (an elevator, a stag station, a teleport): it leads to the other end of the link instead of a gate connection.
- `transition_scene` plays a cinematic between the rooms (`MDSWorldGame`).
- An `MDSGateBarrier` can keep it shut until its requirements are met.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGate`.

**Use it in your game:** One per exit in each **room scene**, named exactly like the gate on the world map (`left1`, `right1`, `top1`, `bot1`, `door1`). The room's **Inspect tab > Write to scene** creates them for you. Its collision shape is the doorway: walking into it (TOUCH) or pressing Up in it (INTERACT, for doors) loads the connected room. Connections live on the map, not in the scene.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `world_file` | String (file) | `""` | World file to read connections from. Empty: the project setting `metroidvania_developer_system/world_file`. |
| `gate_name` | String | `""` | Gate name on the world map. Empty: this node's name. |
| `room_id` | String | `""` | Room id on the world map. Empty: looked up from the owning scene's path. |
| `player_group` | StringName | `&"player"` | Bodies in this group trigger the transition. |
| `spawn_offset` | float | `96.0` | Distance from the gate, towards the room's inside, where players entering through it are placed. |
| `mode` | Mode | `Mode.TOUCH` | TOUCH: the player goes through on contact. INTERACT: a door, entered with `interact_action` while the player stands in it. |
| `interact_action` | StringName | `&"ui_up"` | The action that opens a door (INTERACT mode). |
| `prompt` | String | `"Up: {to}"` | Shown over the gate while the player can use it (INTERACT). `{to}` is replaced with where it leads. |
| `link` | bool | `false` | Leads to the other end of a map link (World map > Links) from this room, instead of the gate connection. The link can name the gate at each end; else the other room's first link gate (or its middle) is the way in. |
| `transition_scene` | PackedScene |  | A scene played over everything between the rooms (a travel cinematic). Its root may have a `play(transition)` method (awaited) or a `finished` signal. |

**Signals** (Node dock > Signals, to connect): `player_entered(transition: Dictionary)`

### 3. `MDSPlayer`

**Is a:** `MDSPlayer` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player.gd`

The Gameplay Kit's player: a CharacterBody2D with components (composition), in the `player` group so `MDSGate`, `MDSBench`, `MDSWorldMapView`, `MDSRoomCamera` and dark rooms' lights find it. `gameplay/player/mds_player.tscn` is the ready-made one:

```gdscript
Player (MDSPlayer)
  CollisionShape2D, Visual, StateMachine (Idle, Run, Jump, Fall, Crouch, WallSlide, WallJump,
  WallCling, Dash, AirDash, Slide, LedgeGrab, LedgeClimb, Climb, Swim, Glide, Fly, Grapple,
  GroundPound, Attack, Hurt, Dead, Rest, Locked), Health, Hurtbox, Knockback, Attacks, InputBuffer,
  WallCheckL, WallCheckR, LedgeCheck, CeilingCheck, InteractArea
```

Missing parts are made when it starts, so a bare MDSPlayer works too.

How it moves is `movement` (`MDSMovementConfig`): run and air control, a jump that is cut short when released, coyote time, a jump buffer, lighter gravity at the apex, corner correction, slopes, moving platforms, dropping through one-way platforms (down + jump). Each movement ability is a state that can only be entered while the player has it (`has_ability`).

With `MDSWorldGame` it keeps its velocity through gates (the game restores it on arrival), and while the game changes rooms it is Locked (no input, no gravity, velocity untouched). A cutscene locks it too (`lock_input`): it stands, falls and stops, and takes no input. On a bench it sits (`mds_bench_rest`) and is healed (`heal_full`). Hits from MDS's environment effects reach its `MDSHealth` (`mds_environment_hurt`, `take_damage`).

**Add it in Godot:** Scene dock > **Instantiate Child Scene** (Ctrl+Shift+A) > `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player.tscn`, under the `MDSWorldGame`.

**Use it in your game:** Instance `res://addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player.tscn` as a direct child of the game. Give it an `MDSMovementConfig` to tune the feel (the Inspector previews the jump arc) and `MDSCombatStats` for health. Replace `Visual` with an `AnimatedSprite2D` for real art: states play animations named after them (`idle`, `run`, `jump`, `dash`...). It needs an `MDSGameplay` beside it in the game, or gates won't see it (it's on the `player` collision layer, 3).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `movement` | MDSMovementConfig |  | How the player moves. Empty: the defaults. |
| `stats` | MDSCombatStats |  | Health, mana and defense (its `MDSHealth` uses them). Empty: the game's (`MDSGameplay`), else 5 health. |
| `light_radius` | float (range) | `170.0` | How far the player's own light reaches in dark rooms, in pixels (with MDS-SRP lighting: a Look with an MDSLightPass). Equipment and buffs with the stat "light_radius" add to it. |
| `body_size` |  | `Vector2(28, 60)` | The size of the body standing (its collision rectangle; the origin is its middle). |
| `animations` | MDSCharacterAnimations |  | Its art: an animation for each of its states and attacks. Empty: the project setting "look/player_animations", else the built-in drawing. |
| `input_enabled` | bool | `true` | Off: the player ignores its controls (cutscenes). |
| `abilities_without_game` | PackedStringArray | `[]` | Abilities the player has when there is no `MDSWorldGame` (a room scene played on its own), besides the project world's start abilities (the generate dialogs' **Already has**). |
| `safe_ground_time` | float | `0.2` | Seconds standing on terrain before the spot counts as safe ground (where hazards send it back). |

**Signals** (Node dock > Signals, to connect): `landed`, `jumped`, `died`, `respawned`, `state_changed(from: StringName, to: StringName)`, `walked`

### 4. `MDSGameplay`

**Is a:** `MDSGameplay` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/mds_gameplay.gd`

The Gameplay Kit's hub: a child of the `MDSWorldGame` root that owns everything the kit adds to a game's progress (items, currency, equipment, story flags, health and mana, enemies that come back after a rest, shops' stock, the corpse, play time and deaths). `MDSWorldGame` stays the one source of rooms, abilities, stored objects and defeats; this node is saved with it (in `ext.gameplay` of the save, see `mds_get_save_data`) and answers its `item:` and `flag:` conditions (`is_condition_met`):

```gdscript
item:red_key               the player has a red_key
item:health_fragment>=4    at least 4 health fragments
flag:bridge_lowered        the flag is set (truthy)
quest:lost_lantern         the quest is done
```

Those work wherever MDS takes a condition: gate `requires`, `MDSGateBarrier`, area objectives, dialogue lines and shop entries. Every change emits its signal and lets the game check its objectives.

Kit nodes find it with `find` (or `find_from`); it finds the game as its parent, else `MDSWorldGame.instance`. There are no autoloads.

**Add it in Godot:** A direct child of the `MDSWorldGame`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGameplay`. Create game scene adds it.

**Use it in your game:** A **direct child of `MDSWorldGame`** (Create game scene adds it). It holds items, currency, flags, health and mana, equipment, the bestiary, and saves them with the game. It also gives gates the player's collision layer, shows ability popups and runs the death flow. Call it from code: `MDSGameplay.find(game).add_item("red_key")`, `set_flag()`, `add_currency()`, `equip()`, `start_quest()`. Fill `items_database` / `abilities_database` with your `.tres` files so ids resolve to names and icons.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game. Empty: the parent, else `MDSWorldGame.instance`. |
| `stats` | MDSCombatStats |  | The player's base health and mana (empty: 5 health, 33 mana). |
| `starting_equip_slots` | int | `3` | Equipment slots a new game starts with (`MDSEquipmentData`, `MDSSlotUpgrade` adds more). |
| `fragments_per_upgrade` | int | `4` | Health fragments (`MDSHealthUpgrade`) that make one more health. |
| `health_unit` | int | `1` | How much health one point is for the player. Damage, healing, upgrades and stats stay written in points; 20 shows 5 points as 100 health, so half a hit can be half. For a health bar (`MDSHud.health_look`). An older save is converted when it loads. |
| `mana_fragments_per_upgrade` | int | `3` | Mana fragments (`MDSManaUpgrade`) that make more mana, and how much. |
| `mana_per_upgrade` | int | `33` | Maximum mana gained per completed mana upgrade. |
| `items_database` | Array[MDSItemData] | `[]` | Items and abilities known by id (their names, icons and effects for the HUD, the inventory, popups and "Requires ..." notices). Items picked up are added, and the built-in abilities (`DATA_DIR`) are always known. |
| `abilities_database` | Array[MDSAbilityData] | `[]` | Your `MDSAbilityData` files, so ability ids show their names and icons. |
| `level_curve` | MDSLevelCurve |  | Experience levels, with the LEVELS progression. |
| `quests_database` | Array[MDSQuestData] | `[]` | The game's quests (`MDSQuestData`): ones not hidden show in the quest log before they start, and ones with `start_when` start by themselves. A quest started from a dialogue line or code is learnt then. |
| `quest_markers` | bool | `true` | Put a quest marker on the map at the room of the step to do (`MDSQuestStep.marker_room`). |
| `show_ability_popups` | bool | `true` | Show `MDSAbilityPopup` when an ability is gained. |
| `death_delay` | float | `1.2` | Seconds between the player's death and the trip back to its bench. |
| `death_overview_time` | float | `0.0` | Seconds an `MDSLevelOverview` child of the game pulls back over the level after a death (skippable; 0: none). |

**Signals** (Node dock > Signals, to connect): `item_changed(id: String, count: int)`, `currency_changed(total: int)`, `flag_changed(flag: String, value: Variant)`, `equipment_changed`, `player_health_changed(current: int, max: int)`, `player_mana_changed(current: int, max: int)`, `player_died`, `boss_started(boss: String)`, `boss_ended(boss: String, won: bool)`, `notice(text: String)`, `level_up(level: int)`, `quest_started(id: String)`, `quest_step_completed(id: String, step: int)`, `quest_completed(id: String)`

### 5. `MDSRoomCamera`

**Is a:** `MDSRoomCamera` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_room_camera.gd`

Camera for `MDSWorldGame` rooms of any shape, driving a `Camera2D` or, when the Phantom Camera addon is installed, `PhantomCamera2D` nodes.

`Irregular rooms.` An L-, T- or U-shaped room is split into camera zones: the largest rectangles that fit in its shape on the map. The camera is limited to the zone the player is in, so it never shows the solid rock in the room's notches, and it glides to the next zone when the player moves into it (like Hollow Knight's camera locks). Zones smaller than the screen grow to the screen size, staying inside the room.

`Room transitions.` Cut, fade to black, slide (the view pans from the old room to the new one while the player waits, like classic Metroid) or blend (the limits glide over and the player keeps moving).

`Backends.` Camera2D: MDS sets the camera's limits (animated) itself. Phantom Camera: one PhantomCamera2D per zone, the active zone gets the highest priority and the PhantomCameraHost tweens between them. The Camera2D needs a PhantomCameraHost child, which is added when missing.

Add it as a child of the MDSWorldGame (Create game scene does). Every setting can also come from the world file (World settings > Camera in the panel) when `use_world_settings` is on.

`Fights.` An `MDSCameraDirector` child borrows the camera for a moment: framing a threat, revealing an arena, punching in, focusing on a node (`get_director`).

`Zoom between rooms.` Like a PhantomCamera2D per room, each room (and each camera zone of an irregular room) can have a zoom of its own (`auto_zoom`): set per room (Inspect tab > Camera zoom), or fitted to the zone so big rooms are seen whole and small ones closer (`zoom_factor`, `min_zoom`, `max_zoom`). The zoom glides there with the room transition and zone changes (`zoom_tween`, `zoom_time`), or snaps.

**Add it in Godot:** A direct child of the `MDSWorldGame`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRoomCamera`. Create game scene adds it.

**Use it in your game:** A child of the game (Create game scene adds it, with a `Camera2D` under the player). It keeps the view inside the room, whatever its shape, and plays the transition between rooms (`room_transition`: cut, fade, slide, blend). `zoom` is the normal zoom; camera zones painted on the map can change it per part of a room. `get_director()` gives its `MDSCameraDirector`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `backend` | Backend | `Backend.AUTO` | AUTO: Phantom Camera when it's installed, else Camera2D. |
| `camera` | Camera2D |  | The Camera2D that renders the game. Empty: the MDSWorldGame's camera, else a new one. |
| `target` | Node2D |  | Node the camera follows. Empty: the MDSWorldGame's player. |
| `use_world_settings` | bool | `true` | Values in the world file (settings.camera) override the ones set here. |
| `zoom` | enum | `Vector2.ONE` | The camera's normal zoom. |
| `transition_style` | Motion | `Motion.GLIDE` | GLIDE: zones, slides, blends and the director's moves glide. CUT: the camera never glides: zone changes and room transitions cut, follow smoothing is off and the director cuts to its view and back (a camera that eases late makes the parallax and the backdrop late too). |
| **Zoom between rooms** | | | |
| `auto_zoom` | AutoZoom | `AutoZoom.OFF` | OFF: always `zoom`. ROOM: a room's own zoom (its `ROOM_ZOOM_KEY` room value, Inspect tab > Camera zoom), else `zoom`. FIT: the zoom that fills the screen with the camera zone the player is in (out in big rooms and zones, in in small ones), times `zoom_factor`, between `min_zoom` and `max_zoom`; a room's own zoom still wins. |
| `zoom_factor` | float (range) | `1.0` | FIT: scales the zoom that fills the zone (above 1 closer, below 1 farther out). |
| `min_zoom` | float (range) | `0.5` | FIT: the farthest out it zooms. |
| `max_zoom` | float (range) | `2.0` | FIT: the closest in it zooms. |
| `zoom_tween` | bool | `true` | Zoom changes glide (on) or snap (off). They glide with the room transition (slide, blend) and zone changes, and over `zoom_time` after a cut or a fade. |
| `zoom_time` | float | `0.6` | Seconds the zoom glides after a cut or a fade into a room. |
| `zoom_trans` | Tween.TransitionType | `Tween.TRANS_SINE` | _(not documented)_ |
| `zoom_ease` | Tween.EaseType | `Tween.EASE_IN_OUT` | _(not documented)_ |
| `zoom_tween_threshold` | float (range) | `0.03` | Zoom changes smaller than this share (0.03: 3%) snap instead of gliding. |
| **Irregular rooms** | | | |
| `confine` | Confine | `Confine.ROOM_SHAPE` | How the camera is kept inside a room: by its shape (zones), by its bounding box, or not. |
| `zone_blend_time` | float | `0.5` | Seconds the camera takes to glide between zones of a room. |
| `zone_trans` | Tween.TransitionType | `Tween.TRANS_SINE` | _(not documented)_ |
| `zone_ease` | Tween.EaseType | `Tween.EASE_IN_OUT` | _(not documented)_ |
| `zone_hysteresis` | float | `32.0` | How far (px) the player must leave a zone before the camera switches zones. Stops flicker at zone edges. |
| **Room transitions** | | | |
| `room_transition` | Transition | `Transition.FADE` | How the view changes rooms: CUT, FADE, SLIDE or BLEND. |
| `transition_time` | float | `0.35` | Seconds for fade, slide and blend. |
| `transition_trans` | Tween.TransitionType | `Tween.TRANS_SINE` | _(not documented)_ |
| `transition_ease` | Tween.EaseType | `Tween.EASE_IN_OUT` | _(not documented)_ |
| `freeze_player_on_slide` | bool | `true` | Freeze the player while a slide pans the view. |
| **Follow** | | | |
| `follow_smoothing` | float | `0.0` | Camera2D position smoothing speed (0 = off). With Phantom Camera: follow damping. |
| `follow_offset` | enum | `Vector2.ZERO` | Offset of the view from the player. |
| `phantom_follow_mode` | int | `2` | PhantomCamera2D follow mode (0 none, 1 glued, 2 simple, 5 framed). |
| `phantom_priority` | int | `20` | Priority given to the active zone's PhantomCamera2D (others get 0). |

**Signals** (Node dock > Signals, to connect): `zone_changed(zone: Rect2)`

### 6. `MDSMovementConfig`

**Is a:** `MDSMovementConfig` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_movement_config.gd`

How the player moves (`MDSPlayer`): one feel profile, in px and seconds. MDS rooms are 1152 x 648 px by default. The Inspector previews the jump arc these values give (height and distance), next to that room size.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSMovementConfig` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSMovementConfig**).

**Use it in your game:** A resource: right-click in the FileSystem dock > Create New > Resource > MDSMovementConfig, save it, and drag it onto the player's `movement`. Select it to see the jump-arc preview in the Inspector (height and distance against a 1152 x 648 room). Defaults: a jump of about 90 px, a double jump of about 180, a dash of 96 px. Design your gaps and ledges around these numbers.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| **Run** | | | |
| `max_run_speed` | float | `260.0` | Top running speed (px/s). |
| `ground_accel` | float | `2000.0` | px/s² while running, and while stopping. |
| `ground_decel` | float | `2400.0` | Slowing down on the ground (px/s²). |
| `air_accel` | float | `1400.0` | Steering in the air (px/s²). |
| `air_decel` | float | `1000.0` | Slowing down in the air (px/s²). |
| **Gravity** | | | |
| `gravity` | float | `1500.0` | Gravity while rising (px/s²). |
| `fall_gravity_multiplier` | float | `1.6` | Falling (going down) is this much heavier, for a snappy arc. |
| `max_fall_speed` | float | `700.0` | Fastest fall (px/s). |
| `apex_threshold` | float | `40.0` | Near the top of a jump (slower than this, px/s, jump held) gravity is lighter. |
| `apex_gravity_multiplier` | float | `0.5` | Gravity near the top of a jump while jump is held. |
| **Jump** | | | |
| `jump_velocity` | float | `520.0` | Upward speed of a jump: sets the jump's height (about 90 px by default). |
| `jump_cut_multiplier` | float | `0.45` | Velocity kept when jump is released early (a short hop). |
| `coyote_time` | float | `0.10` | A jump still works this long after running off a ledge. |
| `jump_buffer_time` | float | `0.12` | A jump pressed this long before landing still happens on landing. |
| `max_air_jumps` | int | `1` | Extra jumps in the air, with the double_jump ability. |
| `corner_correction_px` | float | `6.0` | Nudges the player past a ceiling corner it would bump its head on, up to this many px. |
| **Walls** | | | |
| `wall_slide_speed` | float | `100.0` | Slide speed down a wall (wall_jump). |
| `wall_jump_velocity` |  | `Vector2(300, -500)` | Away from the wall (x) and up (y). |
| `wall_jump_lock` | float | `0.15` | Seconds after a wall jump before steering works again. |
| `cling_hop_velocity` | float | `480.0` | The jump up a wall gripped with cling_grip (pressing toward it and jump), px/s upward. Each press jumps the player up the wall, about speed² / (2 × gravity) px (77 px), and it grips again where the jump tops out. |
| `cling_hop_arc` | float | `24.0` | How far out from the wall that jump arcs, px (0: straight up). The player moves out from the wall at first, is farthest out halfway up, and is back against it at the top, where the grip takes hold. |
| `cling_on_touch` | bool | `true` | With cling_grip: touching a wall in the air grips it, without pressing toward it. Off: the grip needs pressing toward the wall. |
| `cling_slide_speed` | float | `60.0` | How fast a cling grip slides down while nothing is pressed, px/s (0: it holds still). |
| `cling_fast_slide_speed` | float | `280.0` | How fast a cling grip slides down with down held, px/s. |
| `cling_time` | float | `0.0` | Seconds a cling grip holds before it tires and slides down (0: it never tires). |
| `cling_jump_velocity` |  | `Vector2(240, -460)` | Kicking off a wall gripped with cling_grip and no wall_jump: away from the wall (x) and up (y). |
| **Wall run** | | | |
| `wall_run_speed` | float | `480.0` | Speed up a wall, px/s, slowing to nothing over `wall_run_time` (about 110 px up). |
| `wall_run_time` | float | `0.45` | Seconds a run up a wall lasts. One run up a wall and one along an `MDSRunWall` each time the player lands or grips. |
| `wall_run_side_speed` | float | `330.0` | Speed along an `MDSRunWall`, px/s. |
| `wall_run_side_time` | float | `1.1` | How long a run along an `MDSRunWall` holds up before the player drops off, seconds. |
| `wall_run_kick` | Vector2 | `Vector2(300, -460)` | Kicking off a wall run with jump and no `wall_jump`: away (x) and up (y). |
| **Dash and slide** | | | |
| `dash_speed` | float | `600.0` | Dash speed (dash, air_dash). |
| `dash_time` | float | `0.16` | How long a dash lasts (s): dash_speed x dash_time is its distance. |
| `dash_cooldown` | float | `0.35` | Seconds before the next dash. |
| `air_dashes` | int | `1` | Dashes in the air before landing again, with air_dash. |
| `slide_speed` | float | `400.0` | Slide speed (slide). |
| `slide_time` | float | `0.35` | How long a slide lasts (s). |
| **Climb, swim, glide** | | | |
| `climb_speed` | float | `140.0` | Climbing speed on ladders and vines. |
| `swim_speed` | float | `180.0` | Swimming speed. |
| `swim_gravity` | float | `300.0` | Gravity in water: sinking without the swim ability, drifting with it. |
| `glide_fall_speed` | float | `80.0` | Falling speed while gliding. |
| **Fly** | | | |
| `fly_time` | float | `3.0` | Seconds of flight (fly) before the player falls (0: no limit). What is left carries over to the next flight; landing fills it again. |
| `fly_speed` | float | `240.0` | Flying speed in any direction, px/s. |
| `fly_accel` | float | `1400.0` | How fast the flying speed changes, px/s². |
| **Grapple and pound** | | | |
| `grapple_range` | float | `260.0` | How far the grapple reaches a grapple point. |
| `grapple_pull_speed` | float | `700.0` | How fast the grapple pulls. |
| `ground_pound_speed` | float | `900.0` | Speed of the ground pound's slam. |
| **Swing** | | | |
| `swing_catch` | float | `28.0` | How near an `MDSSwingPoint` the hands must come to catch it, px. |
| `swing_pump` | float | `5.0` | Push on a swing from left and right held, rad/s². |
| `swing_damping` | float (range) | `0.15` | Loss of a swing's speed each second (0: none). |
| `swing_max_angle` | float (range) | `120.0` | Furthest a swing goes from straight down, degrees. |
| `swing_rope_max_angle` | float (range) | `80.0` | Furthest a rope goes from straight down, degrees (past level a rope would go slack). |
| `swing_jump_boost` | float | `320.0` | Upward push on letting go with jump, px/s, added to the swing's own speed. |
| `swing_regrab_time` | float | `0.3` | Seconds after letting go before a swing catches the player again. |
| **Floors** | | | |
| `max_floor_angle` | float (range) | `45.0` | Steepest floor walked on (degrees). |
| `floor_snap_length` | float | `8.0` | How far the body sticks to floors going down slopes. |

### 7. `MDSCombatStats`

**Is a:** `MDSCombatStats` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_combat_stats.gd`

Health, mana and toughness of the player, an enemy or a boss (`MDSHealth`).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSCombatStats` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSCombatStats**).

**Use it in your game:** A resource for health, mana, defense, contact damage and resistances. On the player (or on `MDSGameplay.stats` for the whole game), and inside every `MDSEnemyData`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `max_health` | int | `5` | Maximum health. |
| `max_mana` | int | `0` | Maximum mana. |
| `defense` | int | `0` | Taken off every hit (a hit always does at least 1). |
| `contact_damage` | int | `1` | Damage done by touching it (enemies). |
| `resistances` | Dictionary | `{}` | Damage type -> multiplier ({"fire": 0.5, "ice": 2.0}); a type not listed takes 1. |
| `knockback_resistance` | float (range) | `0.0` | 0 to 1: how much less it is pushed back by hits. |

### 8. `MDSBench`

**Is a:** `MDSBench` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_bench.gd`

A bench to rest on: the save point of a room, after Hollow Knight: Silksong's benches. A wrought-iron bench with a cushioned seat and a lantern on a hook, drawn and animated by a shader (shaders/environment/bench.gdshader). The lantern flickers and lights the bench, and motes drift up in its light.

When the player (a node of `MDSEnvironmentEffect.affect_groups`) stands at it, a warm rim shows and `prompt_text` floats above it. Pressing one of `rest_actions` (Up) sits the player down:
- the player is held still on the bench (or its `mds_bench_rest(bench)` runs, for a sitting animation of its own) until one of `leave_actions` is pressed;
- its health is restored (`heal_full()`, `restore_health()`, or `health = max_health`), with `heal_on_rest`;
- the running `MDSWorldGame` saves the game here (`MDSWorldGame.save_game`), with `save_on_rest`: a game started again continues on this bench, dying brings the player back to it (`MDSWorldGame.return_to_save_point`), and the map shows it;
- the bench glows, threads of light rise from it and a ring of light spreads out.

It is in the `bench` and `save_point` groups, so the map, the analysis and "Play from here" know it as a save point, and in `lantern`, so it carries a light in dark rooms. Place it from the Room view's Effects tool (it stands on the floor where you click), or add it like any node.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSBench` under the room's `Effects` node). Its rectangle is set by `size`.

**Use it in your game:** The save point. Place it on a floor in a room; the player rests with Up (interact): full health, mana refilled, the game saved, and this becomes where the player returns after dying. Enemies that respawn on rest come back. It's also an environment effect, so the Room view's Effects tool can place it.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `frame_color` |  | `Color(0.17, 0.15, 0.19)` | _(not documented)_ |
| `trim_color` |  | `Color(0.80, 0.63, 0.36)` | _(not documented)_ |
| `seat_color` |  | `Color(0.42, 0.27, 0.18)` | _(not documented)_ |
| `cushion_color` |  | `Color(0.52, 0.16, 0.22)` | _(not documented)_ |
| `glow_color` |  | `Color(1.0, 0.78, 0.46)` | The lantern's light, the glow while resting and the ring of light when saving. |
| `lantern` | bool | `true` | A lantern hanging from a hook beside the back. |
| `motes` | float (range) | `0.6` | _(not documented)_ |
| **Rest** | | | |
| `rest_actions` | PackedStringArray | `["interact", "ui_up", "move_up"]` | Input actions that sit the player down when it is at the bench (the first ones that exist). |
| `leave_actions` | PackedStringArray | `["ui_left", "ui_right", "ui_down", "move_left", "move_right", "move_down", "jump", "ui_accept", "ui_cancel"]` | Input actions that get the player up again. |
| `reach` | float (range) | `36.0` | How far (px) to each side of the bench the player can be and still sit down. |
| `save_on_rest` | bool | `true` | Resting saves the game (the running `MDSWorldGame`'s `MDSWorldGame.save_game`). |
| `heal_on_rest` | bool | `true` | Resting restores the player's health. |
| `prompt_text` | String | `"Rest"` | Shown above the bench while the player is at it ("" for none). |
| `saved_text` | String | `"Game saved"` | Shown for a moment after the game is saved here ("" for none). |
| `spawn_offset` |  | `Vector2(0, -32)` | Where the player is put when a game loads on this bench, from the bench's feet: up by about half the player's height for a player whose origin is its middle (0 for one whose origin is its feet). |

**Signals** (Node dock > Signals, to connect): `rested(body: Node2D)`, `left(body: Node2D)`

### 9. `MDSGateBarrier`

**Is a:** `MDSGateBarrier` → `StaticBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_gate_barrier.gd`

A physical gate that stays shut until a condition is met, then opens visibly and stays open (also after saving and loading). Put it in a doorway, next to (or under) the `MDSGate` it guards.

The condition is the gate's requirements on the map (`gate`'s `requires`) or `requires`: abilities, keys (`MDSWorldGame.grant_ability`) and stored objects (`object:<id>`) are one mechanism, so a key is just an ability or a stored object.

It needs a collision shape child. Its look is its other children (sprites...), which slide up and fade as it opens, or an AnimationPlayer child with an "open" animation; with neither it draws a plain bar of its collision's size.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGateBarrier`.

**Use it in your game:** A door that stays shut until `requires` is met (`double_jump`, `item:red_key`, `flag:bridge_lowered`, `boss:Warden`), then opens for good (remembered in the save). Put it in front of the gate it guards and give it a CollisionShape2D child. `consume_items` uses the key up. Leave `requires` empty to use the gate's map requirements (set `gate`).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `gate` | MDSGate |  | The gate it guards: its map requirements are the condition. Empty: a parent MDSGate. |
| `requires` | PackedStringArray | `[]` | Requirements instead of the gate's: ability names, "object:<id>" or "boss:<name>". |
| `consume_items` | bool | `false` | Opening takes the items it requires (`item:red_key` uses the key up; see `MDSGameplay`). |
| `open_time` | float | `0.6` | Seconds the opening takes. |
| `lift` | float | `0.0` | How far (px) the look slides up as it opens (0: its collision's height). |
| `bar_color` |  | `Color(0.35, 0.3, 0.26)` | Colour of the bar drawn when it has no look of its own. |

**Signals** (Node dock > Signals, to connect): `opened`

### 10. `MDSWorldMapView`

**Is a:** `MDSWorldMapView` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/ui/world_map_view.gd`

In-game map for non-linear worlds, drawn from the same .mdsworld.json the editor uses.

Reveal rules follow Hollow Knight: a room shows once it is visited, or dimmed when the player owns the map of its area (Cornifer/Shakra); everything else stays hidden. Each room explored (visited) has a check mark (`show_explored_marks`); rooms only on a bought map have none. The save points (benches) found show as bench marks, the one last rested on brighter, and a pin marks where the player is.

```gdscript
map_view.mark_visited(current_room_id)          # on every room change
map_view.map_area("The Greenhouse")             # when the area map is bought
map_view.set_player(current_room_id, player.position)
save["map"] = map_view.get_save_data()
```

`MDSWorldGame` does all of this for the map view it is given, and keeps the map explored across restarts (its exploration file).

With `follow_player` it is a minimap: a corner of the screen showing the rooms around the player (`view_span` px of the world across), instead of everything revealed.

**Markers** (pins) mark places on the map: a boss room, a locked door, a key, a quest's target, the player's own marks. `set_marker` puts one ({position: world px, layer, kind, label, description, color, icon}): a badge with its kind's icon and color (`marker_kinds`: pin, boss, locked_door, key, quest, danger, treasure, note, or your own with `define_marker_kind`), its label (a title) beside it; pointed at (the mouse over it, or the middle of the map on a gamepad), its description shows in a box (`show_marker_info`, `marker_focused`). They are saved with the map. In a game, use `MDSWorldGame.add_map_marker`: the game keeps them and shows them on its maps. With `pins_editable` (the pause menu's map), a click on the map asks for a pin there (`pin_requested`) and a click on a marker for it to go (`pin_clicked`).

**Zoom.** With `zoomable` (the pause menu's map) the full map zooms and moves: the mouse wheel and `map_zoom_in` / `map_zoom_out` (RT / LT, = / -) zoom, from `min_zoom` (the whole map small in the middle) to `max_zoom`, a drag and `map_pan_*` (the right stick, I J K L) move it. Marks and markers keep their size on the screen, and clicks put pins where they point at any zoom.

**Items.** With `show_item_marks` the items of the world's collectibles index (`MDSCollectibles`: pickups, upgrades, abilities, maps) show where they are: open while still to find, ticked once taken (`found_objects`). `item_marks_when` says in which rooms: the rooms visited, or the rooms of an area whose map was found too. A secret wall shows only once found. With `show_area_completion` each area's name has its completion beside it (`area_completion`, set by `MDSWorldGame`).

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSWorldMapView`.

**Use it in your game:** The in-game map. With `follow_player` on it's the minimap (Create game scene puts one at `UI/Map`); the pause menu has a full-screen one. Assign it to `MDSWorldGame.map_view` and the game keeps it up to date: rooms appear as they're visited, benches, the player, markers and pins. `map_area("Area")` reveals an area (a bought map); `reveal_all` shows everything.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `world_file` | String (file) | `""` | The world file to draw (the game sets it). |
| `layer` | int | `0` | The map layer shown (follows the player's room). |
| `reveal_all` | bool | `false` | Show every room (for debugging or a "full map" item). |
| `show_area_names` | bool | `true` | Write area names on the map. |
| `menu_theme` | MDSMenuTheme | `null` | How it is drawn: a menu theme, null for the map's own look. `MDSPauseMenu` gives its map the game's. |
| `show_room_names` | bool | `false` | Write room names on the map. |
| `show_objective` | bool | `true` | Draw the current area's objective under the map (`objective`, set by MDSWorldGame). |
| `background` |  | `Color(0.08, 0.07, 0.07, 0.92)` | _(not documented)_ |
| `padding` | float | `24.0` | Space around the map (px). |
| `show_save_points` | bool | `true` | Draw the save points found (benches), the one last rested on brighter. |
| `save_point_color` |  | `Color(1.0, 0.86, 0.55)` | _(not documented)_ |
| `show_explored_marks` | bool | `true` | A check mark on each room explored (visited), when the room is big enough on the map to hold it. |
| `explored_mark_color` |  | `Color(0.62, 0.95, 0.55)` | _(not documented)_ |
| `player_marker_color` |  | `Color(1.0, 0.42, 0.32)` | The pin marking where the player is. |
| **Items** | | | |
| `show_item_marks` | bool | `false` | Shows the items of the collectibles index: open while still to find, ticked once taken. |
| `item_marks_when` |  | `ItemMarks.VISITED` | In which rooms the items show: the rooms visited, or also the rooms of an area whose map was found. |
| `show_taken_items` | bool | `true` | Items already taken still show, ticked. |
| `show_area_completion` | bool | `false` | Each area's name has its completion (a percentage) beside it. |
| **Zoom** | | | |
| `zoomable` | bool | `false` | The full map zooms and moves (see the class description, `zoom`). |
| `max_zoom` | float (range) | `8.0` | How far it zooms in: this many times the whole map's fit. |
| `min_zoom` | float (range) | `0.25` | How far it zooms out: this share of the whole map's fit (1: no further than every room). |
| `pan_speed` | float | `700.0` | How fast map_pan_* move it, held all the way (screen px a second). |
| **Pins** | | | |
| `show_pins` | bool | `true` | Draw the markers (`pins`). |
| `pins_editable` | bool | `false` | Clicks place pins and take them away (see `pin_requested`, `pin_clicked`). |
| `show_marker_info` | bool | `true` | The description of the marker pointed at shows in a box beside it. |
| `pin_colors` | Dictionary | `{}` | This map's own colors for kinds of markers (kind -> Color), over `marker_kinds`'. |
| **Minimap** | | | |
| `follow_player` | bool | `false` | A minimap: centred on the player, showing `view_span` px of the world across its shorter side, instead of fitting every revealed room. |
| `view_span` | float (range) | `3000.0` | How much of the world a minimap shows across its shorter side (px). |
| `frame_color` |  | `Color(0.85, 0.78, 0.62, 0.8)` | A frame around the minimap. |

**Signals** (Node dock > Signals, to connect): `pin_requested(world_pos: Vector2, map_layer: int)`, `pin_clicked(id: String)`, `marker_focused(id: String)`

### 11. `MDSWorld`

**Is a:** `MDSWorld` → `MDSAnnotations` → `RefCounted` · **File:** `addons/MetroidvaniaDeveloperSystem/core/world.gd`

Non-linear world map: rooms (scenes) placed freely in world pixels and connected by Hollow Knight-style named gates. Saved as `*.mdsworld.json`.

The format combines three proven ideas:
- Tiled/LDtk "free" world layouts: every room is a scene at an x/y position in world pixels, of any size, with no grid constraint.
- Hollow Knight transitions: each room has named gates (left1, right1, top1, bot1, door1...) and each gate stores its target room and the entry gate there. A gate whose target doesn't lead back is a one-way transition (drops, collapsing floors).
- Hollow Knight map zones: rooms belong to named, colored areas.

Rooms, gates and areas are also plain annotations, so `MDSAnalysis` and `MDSValidator` work on worlds exactly like on MetSys maps. At runtime use `get_transition` (see `MDSGate`).

**Add it in Godot:** Edited with the **MetDevSys** dock (world map); saved as `*.mdsworld.json`. In code: `MDSWorld.load_world(path)`, or `game.world`.

**Use it in your game:** Not a node: the world file (`*.mdsworld.json`) as an object. The MetDevSys panel edits it; your code reads it through `game.world` (rooms, areas, gates, requirements, settings).

**Inspector properties**:

_No Inspector properties of its own._

## 2. Progression: abilities, items and the things that gate the map

What the player finds and what blocks the way until they have it. These drive the Progress tab's spheres.

### 12. `MDSAbilityPickup`

**Is a:** `MDSAbilityPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_ability_pickup.gd`

An ability to pick up (the dash, the double jump...): touching it (or pressing interact at it, without `auto_collect`) grants `ability` (`MDSWorldGame.grant_ability`) and it is gone for good (`MDSWorldGame.store_object`: not there when its room loads again, nor after a save and load). `MDSGameplay` then shows the `MDSAbilityPopup`, if the game has one.

It writes `mds_grants = [ability id]` metadata (in the editor too), so the Progress and Issues tabs know where the ability is found, and it is in the `pickup` group.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSAbilityPickup`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Put one where the player earns an ability and set `ability` to its `.tres` (the kit ships `gameplay/data/*.tres`: double_jump, dash, wall_jump, glide...). Touching it grants the ability for good and shows the popup. It also tells the Progress tab where the ability is found.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `ability` | MDSAbilityData |  | The ability granted (`MDSAbilityData`). |
| `auto_collect` | bool | `true` | Touching it collects it; off: interact at it. |
| `radius` | float | `22.0` | Its touch radius (px). |
| `glow_color` |  | `Color(1.0, 0.85, 0.45)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `collected(ability: String)`

### 13. `MDSAbilityData`

**Is a:** `MDSAbilityData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_ability_data.gd`

One unlockable ability of the Gameplay Kit: `id` is what `MDSWorldGame.grant_ability` stores and what gates, barriers and objectives require (`dash` or `ability:dash`). The player's ability states check it with `MDSPlayer.has_ability`; `MDSAbilityPickup` grants it, and `MDSAbilityPopup` shows `display_name`, `description`, `icon` and the glyph of `input_action` when it is gained.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSAbilityData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSAbilityData**).

**Use it in your game:** One per ability: `id` (what gates and states check), name, description, icon and the input action shown in the popup. The kit's are in `gameplay/data/`; add your own next to a new `MDSPlayerState`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | Lowercase id, as the world file and the save store it ("double_jump"). |
| `display_name` | String | `""` | Name shown in the popup and menus. |
| `description` | String (multiline) | `""` | What it does, shown in the popup. |
| `icon` | Texture2D |  | _(not documented)_ |
| `category` | Category | `Category.MOVEMENT` | _(not documented)_ |
| `requires` | PackedStringArray | `[]` | Other abilities it needs to work (informational: shown by the popup and the analysis). |
| `input_action` | StringName | `&""` | The input action that uses it (its key or button is shown by the popup), or empty. |

### 14. `MDSPickup`

**Is a:** `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_pickup.gd`

An item to pick up: a key, a consumable, a charm, a collectible (`item`, `amount`). Touching it (or interact at it, without `auto_collect`) adds it (`MDSGameplay.add_item`). A `persistent` one is gone for good once taken (`MDSWorldGame.store_object`); drops from enemies are not persistent. With `magnet_radius` it flies to a player that comes near.

It writes `mds_grants = ["item:<id>"]` metadata, so the Progress tab knows where each key is found, and it is in the `pickup` group. Subtypes: `MDSHealthUpgrade`, `MDSManaUpgrade`, `MDSSlotUpgrade`, `MDSCurrencyPickup`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPickup`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Keys, consumables, charms, collectibles. Set `item` to an `MDSItemData` (or make one inline) and `amount`. Persistent pickups are gone once taken; enemy drops aren't. Its grant (`item:<id>`) counts for the Progress tab, so `item:` gates and barriers know where the key is.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `item` | MDSItemData |  | The item given (`MDSItemData`). |
| `amount` | int | `1` | How many. |
| `persistent` | bool | `true` | Gone for good once taken (saved). Off for drops. |
| `auto_collect` | bool | `true` | Touching collects it; off: press interact at it. |
| `magnet_radius` | float | `0.0` | A player this close (px) pulls it in (0: never). |
| `magnet_speed` | float | `520.0` | _(not documented)_ |
| `radius` | float | `16.0` | Its touch radius (px). |
| `color` |  | `Color(0.95, 0.8, 0.4)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `collected(id: String, amount: int)`

### 15. `MDSItemData`

**Is a:** `MDSItemData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_item_data.gd`

Any pickup that is not an ability: keys, consumables, equipment (`MDSEquipmentData`), upgrades and collectibles. `id` is what `MDSGameplay.add_item` counts and what `item:<id>` (or `item:<id>>=<n>`) conditions test.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSItemData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSItemData**).

**Use it in your game:** An item: `id`, name, description, icon, category (key, consumable, upgrade, equipment, collectible), stack size, price, and an `effect` when used. Reference it from pickups, shops and drop tables.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | The id requirements and code use (`item:<id>`). |
| `display_name` | String | `""` | Name shown in menus and notices. |
| `description` | String (multiline) | `""` | _(not documented)_ |
| `icon` | Texture2D |  | _(not documented)_ |
| `category` | Category | `Category.KEY` | KEY, CONSUMABLE, UPGRADE, EQUIPMENT or COLLECTIBLE: its inventory tab and behaviour. |
| `max_stack` | int | `99` | How many can be carried (more are not picked up). |
| `value` | int | `0` | What it sells for, or costs in a shop without a price of its own. |
| `effect` | MDSItemEffect |  | What `MDSGameplay.use_item` does with it (consumables), or null. |

### 16. `MDSBreakable`

**Is a:** `MDSBreakable` → `StaticBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_breakable.gd`

A wall, floor or block that breaks: solid terrain (layer 1) with an `MDSHurtbox`. Only attacks whose `MDSAttackData.breaks` list its `kind` damage it (`wall`: any attack; `cracked_floor`: a ground pound; `reinforced`: the super attack; any name of your own), and only once `requires` is met. After `hits` such hits it breaks and stays broken (`MDSWorldGame.store_object`: gone when its room loads again, and after a save and load). A secret wall is a `wall` with no requirement.

It writes `requires` as `mds_requires` metadata, so the scanner ties it to the nearest exit and the Progress tab knows what opens it. Its look is a block of `size` drawn with cracks (its other children, when it has any, are its look instead).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSBreakable`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A wall or floor that breaks under attacks whose `breaks` list its `kind` (`wall`: any attack; `cracked_floor`: a ground pound; `reinforced`: the super attack). Set `hits`, an optional `requires`, and its `size`. Broken walls stay broken. Great for hiding upgrades.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `kind` | String | `"wall"` | Which attacks break it: `wall` (any), `cracked_floor` (ground pound), `reinforced` (super attack), or your own. |
| `hits` | int | `1` | Hits needed to break it. |
| `breaks_from_below` | bool | `false` | It also breaks under any attack that breaks walls when the blow comes from underneath: for a cracked floor a player without the ground pound can end up below, and has to get out. |
| `requires` | PackedStringArray | `[]` | Conditions to meet before hits count. |
| `break_effect` | PackedScene |  | A scene spawned where it breaks (debris). |
| `size` |  | `Vector2(64, 128)` | The block's size (px), centred on the node. |
| `color` |  | `Color(0.42, 0.37, 0.32)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `broken`, `damaged(left: int)`, `deflected(info: MDSDamageInfo)`

### 17. `MDSSecretCover`

**Is a:** `MDSSecretCover` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_secret_cover.gd`

A cover over a hidden place: the foreground in front of it fades away as the player walks in, and stays gone (kept in the save with `MDSWorldGame.store_object`). It has no collision: the player walks through it, and it only notices them. The cover is a rect of `size`, centred on the node. When the game runs, it takes over the room's foreground inside that rect (the Foreground layer's tiles, and the foreground shapes, stamps, animated objects, free tiles and pictures whose middle is in it) and fades them with its own children (sprites, polygons...). It counts as a secret toward completion, and the Gameplay Kit's sounds play `secret_found` when it opens.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSecretCover`. Also on the Room view's **Effects > Gameplay Objects** menu, or with the **Select** tool: select foreground tiles or shapes and press **Make secret cover** to place one over them.

**Use it in your game:** paint a hidden room behind the Foreground layer, select the foreground over it and press Make secret cover; the player finds it by walking into what looks like a wall.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(192, 128)` | Its size (px), centred on the node. |
| `take_foreground` | bool | `true` | Takes the room's foreground inside its rect when the game runs, to fade it. |
| `fade_time` | float | `0.4` | Seconds the fade takes. |
| `revealed_alpha` | float | `0.0` | How see-through it is once found (0: gone). |

**Signals** (Node dock > Signals, to connect): `revealed`

### 18. `MDSSwitch`

**Is a:** `MDSSwitch` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_switch.gd`

A lever, a pressure plate or a crystal to strike: it sets the story flag `flag` (`MDSGameplay.set_flag`), so barriers and gates that require `flag:<name>` open, objectives complete and dialogue changes. `trigger`: hit it with an attack (HIT), interact at it (INTERACT) or step on it (STEP). `mode`: ONE_SHOT stays on (kept by the flag, also after a save and load), TOGGLE flips it on and off, TIMED turns it off again after `time` seconds, CYCLE counts the flag round `steps` values (0, 1, 2, then 0 again): a wheel with several settings, such as the level of an `MDSRisingGround` (`flag:<name>=2` is met at the third), SET sets the flag to `value`: several switches with one flag, each its own setting (a valve for each level). With `requires` it does nothing until those conditions are met.

It writes `mds_grants = ["flag:<name>"]` metadata, so the analysis treats it as granting the flag.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSwitch`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A lever, plate or crystal that sets story flag `flag`. `trigger`: HIT (strike it), INTERACT (press Up) or STEP; `mode`: ONE_SHOT, TOGGLE, TIMED or CYCLE. Barriers and gates with `flag:<name>` open when it flips.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `flag` | String | `""` | The story flag it sets (`flag:<name>` opens barriers). |
| `mode` | Mode | `Mode.ONE_SHOT` | ONE_SHOT (stays on), TOGGLE, TIMED, CYCLE, or SET (sets the flag to `value`). |
| `value` | int | `1` | SET: the value it sets the flag to. Several switches with one flag are each a setting. |
| `locked_text` | String | `""` | Told to the player while `requires` isn't met (empty: what is missing). |
| `time` | float | `5.0` | Seconds a TIMED switch stays on. |
| `steps` | int | `3` | How many values the flag goes round (CYCLE). |
| `start_step` | int | `0` | The flag's value before it is first turned (CYCLE). |
| `requires` | PackedStringArray | `[]` | Conditions it needs to work: `item:crank`, `flag:power`, an ability. |
| `trigger` | Trigger | `Trigger.HIT` | HIT (strike it), INTERACT (press Up) or STEP (stand on it). |
| `prompt` | String | `"Pull"` | Shown over it while the player can interact (INTERACT). |
| `size` |  | `Vector2(40, 48)` | _(not documented)_ |
| `on_color` |  | `Color(0.5, 1.0, 0.6)` | _(not documented)_ |
| `off_color` |  | `Color(0.85, 0.5, 0.35)` | _(not documented)_ |
| `at_start` | bool | `false` | The flag stands at `value` before any of the switches that set it is used (SET), so that what goes by `flag:<name>=<value>` is right from the start. |

**Signals** (Node dock > Signals, to connect): `switched(on: bool)`, `turned(value: int)`

### 19. `MDSShortcutDoor`

**Is a:** `MDSShortcutDoor` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_shortcut_door.gd`

A shortcut in one node: a barrier with a switch on one side of it. The switch sets the door's own `flag`, which opens the barrier for good (kept in the save), so the door opens only from the switch's side; from the other side the barrier is in the way of the switch. When the game runs it makes an `MDSGateBarrier` and an `MDSSwitch` as its children. With `flag` empty, the editor names one for it (`shortcut_<scene>_<node>`) once it is in a saved scene. It writes `mds_grants` and `mds_requires` metadata for that flag, so the analysis treats the way through as one-way until the switch's side is reached. The Room view draws the barrier, the switch and an arrow for the side it opens from.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSShortcutDoor`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** stand it in the doorway between a late area and the start, with its switch on the late side, so the player opens the way home once they get there.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `flag` | String | `""` | The story flag its switch sets and its barrier needs. Empty: named for it. |
| `switch_side` | SwitchSide | `SwitchSide.LEFT` | The side its switch is on, the only side it opens from. |
| `switch_distance` | float | `72.0` | How far the switch stands from the middle of the barrier (px). |
| `trigger` | Trigger | `Trigger.INTERACT` | INTERACT: the player presses interact at the switch. STEP: stepping on it opens the door. |
| `prompt` | String | `"Open"` | Shown over the switch while the player can interact (INTERACT). |
| `size` | Vector2 | `Vector2(32, 128)` | The barrier's size (px), standing on its bottom middle. |
| `open_time` | float | `0.6` | Seconds the opening takes. |
| `bar_color` | Color | `Color(0.35, 0.3, 0.26)` | The colour the barrier is drawn in. |

**Signals** (Node dock > Signals, to connect): `opened`

### 20. `MDSHealthUpgrade`

**Is a:** `MDSHealthUpgrade` → `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_health_upgrade.gd`

A health fragment: every `fragments_per_upgrade` of them raise maximum health by one (`MDSGameplay.raise_max_health`). They are counted as the item `health_fragment` (so `item:health_fragment>=4` works) and are persistent.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSHealthUpgrade`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A health fragment: every `fragments_per_upgrade` (4) raise maximum health by one. Counted as item `health_fragment`, so `item:health_fragment>=4` works in requirements.

**Inspector properties** (plus those of `MDSPickup`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `fragments_per_upgrade` | int | `4` | _(not documented)_ |

### 21. `MDSManaUpgrade`

**Is a:** `MDSManaUpgrade` → `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_mana_upgrade.gd`

A mana fragment: every `fragments_per_upgrade` of them raise maximum mana by `mana_per_upgrade`. Counted as the item `mana_fragment`; persistent.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSManaUpgrade`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPickup`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `fragments_per_upgrade` | int | `3` | _(not documented)_ |
| `mana_per_upgrade` | int | `33` | _(not documented)_ |

### 22. `MDSSlotUpgrade`

**Is a:** `MDSSlotUpgrade` → `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_slot_upgrade.gd`

A notch for equipment: one more slot (`MDSGameplay.equip_slots`) for charms. Counted as the item `equip_slot`; persistent.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSlotUpgrade`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPickup`):

_No Inspector properties of its own._

### 23. `MDSCurrencyPickup`

**Is a:** `MDSCurrencyPickup` → `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_currency_pickup.gd`

Currency (Hollow Knight's geo): `amount` of it, pulled to the player who comes near, never persistent. Enemies drop it.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCurrencyPickup`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPickup`):

_No Inspector properties of its own._

### 24. `MDSCheckpoint`

**Is a:** `MDSCheckpoint` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_checkpoint.gd`

A checkpoint in a room of hazards: touched, it is where spikes and pits (`MDSHazard` RESPAWN, lava) send the player back to, in this room, instead of the last safe ground. It is not a save point (benches are) and nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCheckpoint`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** In rooms full of spikes or pits: touched, it's where hazards send the player back to (instead of the last safe ground). Not a save point.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(48, 96)` | _(not documented)_ |
| `respawn_offset` |  | `Vector2(0, -32)` | Where the player is put back, from the node (its feet): up by about half the player's height. |
| `color` |  | `Color(0.55, 0.85, 1.0)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `reached`

### 25. `MDSHazard`

**Is a:** `MDSHazard` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_hazard.gd`

Spikes, thorns or a pit, a saw, a laser, a fire jet, a crusher or an electric fence: an area of `size` (centred on the node) with an `MDSHitbox` of the HAZARD team. DAMAGE hurts the player and knocks it back; RESPAWN hurts it, then puts it back on the last safe ground (or the `MDSCheckpoint` touched in the room), as Hollow Knight's spikes do. While the player touches it no ground counts as safe. The player's down attack in the air bounces off it (pogo). Nothing is saved: benches stay the only save points.

`control` turns it on and off: TIMED by a cycle (`on_time`, `off_time`, `time_offset`, with a warning `warn_time` before it comes on), FLAG while a story flag is set (an `MDSSwitch`'s; `flag_inverted` for the other way round), MANUAL from game code (`turn_on()`, `turn_off()`, `toggle()`). Off, it doesn't hurt. `travel` moves it there and back while it is on (`travel_time`, `travel_wait`; `travel_style` CRUSH slams out fast and rises slowly). It makes sound as it warns, comes on, runs and goes off: built-in sounds for each look (`MDSHazardSounds`) or your own (`sound_on`, `sound_loop`, `sound_warn`, `sound_off`, `sound_hit`). Signals `turned_on`, `turned_off`, `warned` and `slammed` tell, and MDS 2.5D shows each look in 3D. Pop-up spikes animated in a room's 3D scene (under an `MDS25DClipBodies`) follow `control` too: off, their part stays in and they don't hurt; they sound as they come out and go in (`set_out()`, `is_out()`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSHazard`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Spikes, thorns or a pit: an area of `size`. RESPAWN mode hurts and sends the player back to safe ground (Hollow Knight's spikes); DAMAGE only hurts. A down attack bounces off it (pogo). For a trap that comes and goes, set `control` to TIMED (fire jets in a row, each with its own `time_offset`), FLAG (lasers a lever turns off) or MANUAL (game code), and `travel` for a saw on a rail or a crusher.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `mode` | Mode | `Mode.RESPAWN` | RESPAWN (hurt and back to safe ground) or DAMAGE (hurt and knocked back). |
| `damage` | int | `1` | Health lost per touch. |
| `knockback` |  | `Vector2(240, -340)` | _(not documented)_ |
| `size` |  | `Vector2(128, 32)` | The hazard's area (px, centred). |
| `look` | Look | `Look.SPIKES` | SPIKES, THORNS, PIT, NONE (your own art), SAW, LASER, FLAME (a fire jet), CRUSHER or ELECTRIC (a fence). |
| `control` | Switching | `Switching.ALWAYS` | ALWAYS, TIMED (`on_time`, `off_time`, `time_offset`), FLAG (`flag`, `flag_inverted`) or MANUAL (`start_on`; `turn_on()`, `turn_off()`, `toggle()`). |
| **Control** | | | |
| `start_on` | bool | `true` | MANUAL: whether it starts on. |
| `on_time` | float (range) | `1.5` | TIMED: seconds on in each cycle. |
| `off_time` | float (range) | `1.5` | TIMED: seconds off in each cycle. |
| `warn_time` | float | `0.4` | Seconds of warning before it comes on (a timed one, or `turn_on(true)`). |
| **Control** | | | |
| `time_offset` | float | `0.0` | TIMED: seconds into the cycle it starts at, so a row of jets fires one after another. |
| `flag` | String | `""` | FLAG: the story flag that turns it on (`MDSGameplay.set_flag`; an `MDSSwitch`'s flag). |
| `flag_inverted` | bool | `false` | FLAG: on while the flag is NOT set instead (a lever that switches the lasers off). |
| `travel` | Vector2 | `Vector2(0, 0)` | How far it moves there and back while on (px); `travel_time`, `travel_wait`, `travel_style` (SMOOTH or CRUSH). |
| **Travel** | | | |
| `travel_time` | float (range) | `2.0` | Seconds one way. |
| `travel_wait` | float (range) | `0.4` | Seconds it waits at each end. |
| `travel_style` | Travel | `Travel.SMOOTH` | SMOOTH: eased both ways. CRUSH: slams out in a fifth of `travel_time`, rises back slowly. |
| `sound` | bool | `true` | Sounds as it warns, comes on, runs and goes off; the look's built-in ones unless `sound_on`, `sound_loop`, `sound_warn`, `sound_off` or `sound_hit` are set. `sound_volume_db`, `sound_range`, `sound_bus`. |
| **Sound** | | | |
| `sound_on` | AudioStream |  | Your own sounds; empty ones use the look's built-in sound (`MDSHazardSounds`). |
| `sound_loop` | AudioStream |  | _(not documented)_ |
| `sound_warn` | AudioStream |  | _(not documented)_ |
| `sound_off` | AudioStream |  | _(not documented)_ |
| `sound_hit` | AudioStream |  | A crusher's slam, landing. |
| `sound_volume_db` | float (range) | `-4.0` | _(not documented)_ |
| `sound_range` | float (range) | `900.0` | How far away it can be heard (px). |
| `sound_bus` | StringName | `&"SFX"` | _(not documented)_ |
| `color` |  | `Color(0.78, 0.78, 0.82)` | _(not documented)_ |
| `pogo` | bool | `true` | The player's down attack in the air bounces off it. Off for what must not be a step up. |
| `hurts_enemies` | bool | `false` | It hurts enemies too, each at most once a second: something heavy to lure them under. |
| `strikes_objects` | bool | `false` | It also strikes what an attack would set off, as an attack does: a switch, a gong, an `MDSToppling`, a boss caught in its loop (`MDSTimeLoop`). |
| `enemy_damage` | int (range) | `0` | Its damage to enemies (0: as much as to the player). |
| `depth_reach` | float (range) | `0.0` | One that swings out of the play plane (`MDSPendulum`, DEPTH) hurts only this near to it (px; 0: as near as the pendulum's `reach`). Less than half of what is swung leaves time to slide under it. |
| `damage_type` | String | `"physical"` | The hit's damage type (resistances scale it). |
| `status` | MDSStatusEffect |  | A status it puts on the player as it hurts it: a swamp that poisons, embers that burn. |

**Signals** (Node dock > Signals, to connect): `turned_on`, `turned_off`, `warned`, `slammed`

### 26. `MDSClimbable`

**Is a:** `MDSClimbable` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_climbable.gd`

A ladder or vines: with the `climb` ability, up or down while in it climbs. A marker of `size` (centred on the node); nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSClimbable`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(40, 240)` | _(not documented)_ |
| `look` | Look | `Look.VINES` | _(not documented)_ |
| `color` |  | `Color(0.35, 0.6, 0.3)` | _(not documented)_ |

### 27. `MDSSwimZone`

**Is a:** `MDSSwimZone` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_swim_zone.gd`

Water the player is in: with the `swim` ability it swims freely, without it it sinks slowly and moves slower. `MDSWater` makes one over its rectangle when its `MDSWater.swimmable` is on; add one yourself for water of your own. `size` is centred on the node.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSwimZone`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(480, 200)` | _(not documented)_ |

### 28. `MDSGrapplePoint`

**Is a:** `MDSGrapplePoint` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_grapple_point.gd`

A ring the player's grapple hooks (`grapple` ability): the nearest one in reach and in sight when grapple is pressed pulls the player to it. A marker: nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGrapplePoint`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `enabled` | bool | `true` | _(not documented)_ |
| `radius` | float | `14.0` | _(not documented)_ |
| `color` |  | `Color(0.75, 0.9, 1.0)` | _(not documented)_ |

### 29. `MDSSwingPoint`

**Is a:** `MDSSwingPoint` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_swing_point.gd`

A pole, bar or rope the player swings on. With the `swing` ability, the player's hands coming within `MDSMovementConfig.swing_catch` px of it in the air catch it (down held doesn't), and the player swings below it like a pendulum (the **Swing** state), keeping the speed it came in with. Left and right pump the swing, jump lets go with the swing's speed and a push up, and down drops off. A BAR holds the player at arm's length; a ROPE can be caught anywhere along it, `length` px long. Catching one gives back the air jumps and air dashes, as landing does. A marker: nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSwingPoint`. Also on the Room view's **Effects > Gameplay Objects** menu (**Swing bar**, **Swing rope**).

**Use it in your game:** A row of bars across a pit, swung from one to the next, or a rope that flings the player up to a ledge when let go at the top of its arc.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `enabled` | bool | `true` | Off, it can't be caught. |
| `kind` | Kind | `BAR` | BAR (hands on it) or ROPE (hangs `length` px). |
| `length` | float | `140.0` | A rope's length, from the point to the hands, px. |
| `width` | float | `56.0` | A bar's width, as drawn, px. |
| `color` | Color | `Color(0.78, 0.66, 0.42)` | How it is drawn. |

### 30. `MDSRunWall`

**Is a:** `MDSRunWall` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_run_wall.gd`

A stretch of back wall to run along, over a pit. With the `wall_run` ability, jumping into it while pressing left or right runs along it (`MDSMovementConfig.wall_run_side_speed`) for `MDSMovementConfig.wall_run_side_time` seconds, holding up, and then the player drops off. Caught near its bottom edge, the run climbs onto its middle first; it lasts while any of the body is on it. Jump kicks off it, up and on in the way the run went. A marker of `size`, centred on the node: nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRunWall`. Also on the Room view's **Effects > Gameplay Objects** menu (**Run wall**).

**Use it in your game:** A gap too wide to jump, crossed by running along the wall behind it; or two run walls one after another with a kick-off between them.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(480, 120)` | Its area, centred on the node. The run holds only while the player is inside it. |
| `enabled` | bool | `true` | Off, it can't be run along. |
| `color` | Color | `Color(0.62, 0.55, 0.45)` | How it is drawn. |

### 31. `MDSPuzzle`

**Is a:** `MDSPuzzle` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_puzzle.gd`

A puzzle, and the autosave when it is solved. Once every condition of `solved_when` is met it is solved for good, and with `save_when_solved` the game saves: dying, or loading the save, brings the player back to this node with the puzzle done. A bench rested on later takes over. `is_solved()`, `solve()`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPuzzle`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Stand one on safe ground in each puzzle room, where the player should come back to (not where rising ground or a falling object could shut them in), with the puzzle's switch flags in `solved_when`. Put the flags of the puzzle's own steps in `reset_flags`, so it starts afresh after dying. Give a long puzzle one for each step.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `solved_when` | PackedStringArray | `[]` | All of these solve it: `flag:lever_1`, `flag:level=2`, `item:gear>=3`, an ability, `boss:<name>`. |
| `flag` | String | `""` | A story flag set when it is solved, for barriers, quests and dialogue. |
| `save_when_solved` | bool | `true` | Saves the game when it is solved, and brings the player back here after dying. |
| `reset_flags` | PackedStringArray | `[]` | Story flags cleared as the room is entered while it isn't solved. |
| `saved_text` | String | `"Progress saved"` | Shown when the game saved (empty: nothing). |

**Signals** (Node dock > Signals, to connect): `solved()`

### 32. `MDSRisingGround`

**Is a:** `MDSRisingGround` → `StaticBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_rising_ground.gd`

Solid ground whose surface rises and sinks between set heights: sand, mud, snow, a floor on pistons. The story flag `flag` holds the level, so all with the same flag move together, in every room, and it is kept in the save. Rising, it lifts the player and enemies (and waits while a ceiling is in the way); sinking, it lets them down. The room check counts it as a floor at each height.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRisingGround`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** An `MDSSwitch` with Mode CYCLE and the same `flag` is the wheel that turns it. High ground reaches high doors and covers low ones; `flag:<name>=2` is met at that level.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `flag` | String | `"ground_level"` | The story flag that holds the level (0, 1, 2...). |
| `heights` | PackedFloat32Array | `[0, 96, 192]` | Height of the surface above the node at each level, px (0: gone). |
| `start_level` | int | `0` | The level while the flag isn't set yet. Give all with one flag, and their switch (`start_step`), the same. |
| `width` | float | `256.0` | Its width, px. |
| `speed` | float | `120.0` | How fast it rises and sinks, px/s. |
| `color` | Color | `Color(0.62, 0.56, 0.45)` | How it is drawn, in 2D and by MDS 2.5D. |
| `counts` | PackedStringArray | `[]` | Its level is how many of these are met (`flag:<name>`, an item, an ability), instead of what `flag` says. |
| `thickness` | float | `0.0` | Only this much of it is solid, below its surface (px; 0: all of it, down to the node): a raft. |
| `one_way` | bool | `true` | With a `thickness`: jumped through from below, and dropped through with down + jump. |
| `drops` | bool | `false` | With a `thickness`: it falls when its level goes down, and hits what is under it. A float whose water is shut off. |
| `enemy_damage` | int | `5` | With `drops`: damage to an enemy under it. |
| `damage` | int | `1` | With `drops`: damage to the player under it. |
| `surface` | StringName | `&""` | What it is made of, for the player's steps on it (`MDSSoundBank.DEFAULT_EVENTS`): sand, mud, snow... Empty: nothing special. |

**Signals** (Node dock > Signals, to connect): `started(level: int)`, `settled(level: int)`, `dropped()`

### 33. `MDSRewindable`

**Is a:** `MDSRewindable` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_rewindable.gd`

Makes an object one the player can rewind with the `rewind` ability (Y, gamepad right stick press). PLACED: the object goes back to where it was before it fell or broke, `past_offset` and `past_rotation` from where it stands, and stays (kept in the save), or only for `hold_time` seconds unless `holds_when` is met. MOTION: a body that moves by itself goes back along its own last movement.

**Add it in Godot:** Select the object in a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRewindable`.

**Use it in your game:** A fallen arch in a doorway that rises again; a counterweight that holds only a moment, until a hook (`holds_when`) catches it; a vault that comes down behind the player once a story flag is set (`falls_when`); a crate that rolled into a pit. Use an `MDSPlatform` for solids, so whoever stands on them rides along. Under an `MDSToppling` it stands the column up again; only `reach` and `rewind_time` matter there.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `target` | NodePath |  | The object. Empty: the parent. |
| `mode` | Mode | `Mode.PLACED` | PLACED or MOTION. |
| `flag` | String | `""` | The story flag set once it is back (empty: only the object is remembered). |
| `requires` | PackedStringArray | `[]` | Conditions to rewind it at all. |
| `reach` | float | `240.0` | How near the player must be, px. |
| `rewind_time` | float | `0.8` | Seconds going back takes. |
| `past_offset` | Vector2 | `Vector2(0, -128)` | PLACED: where it was, from where it stands. |
| `past_rotation` | float | `0.0` | PLACED: how it was turned, degrees. |
| `hold_time` | float | `0.0` | PLACED: seconds it holds before it falls again (0: it stays). |
| `holds_when` | PackedStringArray | `[]` | PLACED: met while it holds, it stays for good. |
| `moving_flag` | String | `""` | A story flag set as soon as it begins going back and cleared when it falls again: for what moves along with it (an MDS25D clip). `flag` is only set once it is back. |
| `falls_when` | PackedStringArray | `[]` | PLACED: it stands where it was until these are met, then falls to where the room has it (empty: it lies there from the start). |
| `fall_time` | float | `0.3` | PLACED: seconds falling takes. |
| `past_solid` | bool | `true` | PLACED: off, it has no collision where it was (a vault overhead, a wall's stones). |
| `seconds` | float | `3.0` | MOTION: how much of its last movement is remembered. |
| `show_mark` | bool | `true` | A ring over it while the player can rewind it. |
| `mark_color` | Color | `Color(0.75, 0.6, 1.0)` | The ring's colour. |

**Signals** (Node dock > Signals, to connect): `rewinding()`, `rewound()`, `fell_back()`, `fell()`

### 34. `MDSSequence`

**Is a:** `MDSSequence` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_sequence.gd`

Things to use in the right order: bells or pipes that play a tune, tiles to step on, levers. Its `MDSSwitch` children are the things, numbered 1, 2, 3 as they stand in the tree. Each sounds its note and has its number over it as dots. A wrong one only means starting over.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSequence`, then add `MDSSwitch` nodes under it with Mode TIMED (`time` about 0.25) and no flag. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Set `order` and `flag`, open the way with that flag, and put an `MDSSequenceHint` where the player can learn the order. Keep switches used with interact further apart than the player is wide.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `order` | PackedInt32Array | `[1, 2, 3]` | The numbers of the switches in the order to use them. One can come more than once. |
| `flag` | String | `""` | The story flag set when it is solved. |
| `notes` | PackedFloat32Array | `[]` | The pitch of each switch in Hz (0: silent). Switches beyond the list go up a five-note scale. |
| `volume_db` | float (range) | `-8.0` | How loud the notes are. |
| `show_marks` | bool | `true` | Shows each switch's number over it as dots. |
| `mark_height` | float | `96.0` | How high over a switch its mark is, px. |
| `mark_color` | Color | `Color(0.75, 0.9, 1.0)` | The colour of the marks. |

**Signals** (Node dock > Signals, to connect): `advanced(step: int)`, `mistaken()`, `completed()`

### 35. `MDSSequenceHint`

**Is a:** `MDSSequenceHint` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_sequence_hint.gd`

Tells the player the order of an `MDSSequence`, or a part of it, when they press interact at it: it sounds the notes one after another and shows their marks over itself.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSequenceHint`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Set `sequence` to the `MDSSequence`. Two hints, each with half of the tune (`first`, `count`), make the player look for both.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `sequence` | NodePath |  | The `MDSSequence` it tells about. |
| `first` | int (range) | `1` | The first step of the order it tells. |
| `count` | int (range) | `0` | How many steps (0: to the end). |
| `flag` | String | `""` | A story flag set once it has been heard to its end. |
| `prompt` | String | `"Listen"` | Shown over it while the player can use it. |
| `gap` | float (range) | `0.6` | Seconds from one note to the next. |
| `stay` | float | `3.0` | Seconds the marks stay after the last note. |
| `size` | Vector2 | `Vector2(48, 48)` | Its area, px. |

**Signals** (Node dock > Signals, to connect): `heard()`

### 35a. `MDSCurrent`

**Is a:** `MDSCurrent` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_current.gd`

Moving water or air that carries the player: a waterfall that runs up, a draught in a shaft, a stream along a tunnel. Inside its `size` the player is brought to the speed `flow` at `strength`, and still steers and jumps as anywhere in the air. An upward one holds the player at its top; holding down sinks through it.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCurrent`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Give several currents `runs_when` with values of one flag (`flag:flow=0`, `flag:flow=1`...) and a switch in Mode SET for each value: one stream sent to one place at a time. `at_start` on the switch of the first says where it runs before anyone turns it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(128, 512)` | Its area, px, centred on the node. |
| `flow` | Vector2 | `Vector2(0, -520)` | The speed it brings the player to (px/s): up is `(0, -500)`. |
| `strength` | float (range) | `3600.0` | How hard it pulls (px/s²). Below the player's gravity an upward one only slows the fall. |
| `runs_when` | PackedStringArray | `[]` | It runs only while all of these are met (`flag:<name>`, an ability, an item). Empty: always. |
| `holds_at_end` | bool | `true` | The player comes to rest at its far end instead of being thrown out of it. |
| `sink_speed` | float (range) | `180.0` | How fast the player goes against it while holding the other way (px/s; 0: can't). |
| `carries_enemies` | bool | `false` | It carries enemies too. |
| `color` | Color | `Color(0.55, 0.85, 1.0, 0.35)` | How it is drawn, in 2D and by MDS 2.5D. |

**Signals** (Node dock > Signals, to connect): `started()`, `stopped()`, `entered(body: Node2D)`, `left(body: Node2D)`

### 35b. `MDSPlane`

**Is a:** `MDSPlane` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_plane.gd`

What is in only one plane of a room. Everything under this node, solid or not, is there only while the player is in its `plane`; what is under no `MDSPlane` is in all of them. With the `layer_shift` ability (the action `shift`: H, a gamepad's first paddle) the player steps from plane to plane where nothing solid is in the way.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPlane`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Two nodes, `Front` (plane 0) and `Back` (plane 1, `depth` -2.5 or so in 2.5D), with a wall in each at another place: the way is found by going between them. The player's plane is the story flag `plane`, so `flag:plane=1` is a condition too. Enemies with `follows_planes` come after the player.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `plane` | int (range) | `1` | The plane it is: 0 is the one in front, where the player usually is. |
| `depth` | float (range) | `0.0` | Where the plane is in 2.5D: metres in front of (+) or behind (-) the play plane. |
| `away_alpha` | float (range) | `0.25` | How much of its 2D drawing shows while the player is in another plane. |

### 35c. `MDSPour`

**Is a:** `MDSPour` → `MDSSwitch` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_pour.gd`

Pours from one vessel into another, as much as fits: jars of water, scales with sand, a tank and its pump. How much is in a vessel is a story flag with a number. No `source`: a spring that fills `flag` up. No `flag`: a drain that empties `source`. The rest is an `MDSSwitch`'s.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPour`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A jar of five, a jar of three, and exactly four are wanted: two springs, two drains and one each way, and an `MDSPuzzle` that is solved when `flag:jar_five=4`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `source` | String | `""` | The story flag of the vessel it pours from. Empty: a spring. |
| `source_start` | int (range) | `0` | How much is in `source` before anyone touches it. |
| `capacity` | int (range) | `5` | How much `flag` holds. |
| `start` | int (range) | `0` | How much is in `flag` before anyone touches it. |

**Signals** (Node dock > Signals, to connect): `poured(amount: int)`, and an `MDSSwitch`'s

### 35d. `MDSSoundEmitter`

**Is a:** `MDSSoundEmitter` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_sound_emitter.gd`

Sounds of one object, or of a place. Under an object it hears the object's signals and plays its own events for them, in place of the kit's. It can hum while the object is there or moves, and make a sound now and then.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSoundEmitter`.

**Use it in your game:** Under a lever that is a great valve: `on_signals` `{"switched": "valve"}`. On its own beside a pool: `every_event` `drip`, `every` (2, 6). Each is an event of the game's `MDSSoundBank`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `on_signals` | Dictionary[StringName, StringName] | `{}` | The parent's signals and the event each plays (an empty event: none, not the kit's either). |
| `loop_event` | StringName | `&""` | Plays on and on, following the emitter: its stream should loop. |
| `loop_when` | PackedStringArray | `[]` | The loop is on only while all of these are met (`flag:mill`, an ability...). |
| `loop_while_moving` | bool | `false` | The loop is on only while the parent moves (a lift, a swinging gate). |
| `every_event` | StringName | `&""` | Plays again and again... |
| `every` | Vector2 | `Vector2(3.0, 8.0)` | ...after between x and y seconds... |
| `every_when` | PackedStringArray | `[]` | ...while all of these are met. |

### 35e. `MDSAnchorable`

**Is a:** `MDSAnchorable` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_anchorable.gd`

Makes an object one the player can hold still in time, with the `time_anchor` ability (the action `anchor`: N, a gamepad's second paddle). Held, it stops where it is, in the air too. It hurts nobody, and what is solid of it stays solid. One thing is held at a time, for `MDSPlayerPowers.anchor_time` seconds. Enemies need none: each can be held (`MDSEnemy.can_be_held`; a boss only when it is turned on), and is solid while it is.

The anchor takes the nearest one, and a mark shows which. What is behind the player counts as further, and so does what they stand on, so from one swinging bell they reach for the next. What swings toward the camera and back can be held as it goes by, or while the player rides on it.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSAnchorable`.

**Use it in your game:** Put it under a swinging bell, a saw or a moving platform. For something to stand on only while it is held, give it a `flag` and add an `MDSPlatform` with `solid_when = ["flag:<flag>"]`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `target` | NodePath | `^""` | The object. Empty: the parent. |
| `requires` | PackedStringArray | `[]` | Conditions to hold it at all (empty: only the ability). |
| `reach` | float | `320.0` | How near the player must be (px). |
| `hold_time` | float | `0.0` | Seconds it holds (0: as long as the player's anchor does). |
| `flag` | String | `""` | The story flag set while it is held. |
| `show_mark` | bool | `true` | A mark on it while it can be held, and the time left while it is. |
| `mark_color` | Color | `Color(1, 0.82, 0.4)` | The mark's color. |

**Signals** (Node dock > Signals, to connect): `held()`, `released()`

### 35f. `MDSPendulum`

**Is a:** `MDSPendulum` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_pendulum.gd`

Swings what is under it about itself, as a pendulum. Place it where they hang from, and its children (`MDSHazard`, `MDSPlatform`, any `Node2D`) where they hang when it is still. They turn with the swing; platforms stay level, so they can be stood on. With an `MDSAnchorable` under it the player can hold it still.

**Toward the camera and back** (`swing` DEPTH): it swings out of the play plane and in again, and crosses it twice in each swing. What hangs from it touches the player and enemies only there, within `reach`:

- an `MDSPlatform` is boarded as it comes by, and carries who stands on it out and in; it is highest at both ends of the swing, so it lifts them too. Who jumps off out there lands back in the play plane.
- an `MDSHazard` hurts only near the play plane (`depth_reach`). With `hurts_enemies` it hits enemies as well.
- an `MDSAnchorable` stops it by the walkway as a step, or out there while the player rides on it.

Seen from the side the 2D shapes only rise and sink: it is made for MDS 2.5D, which draws all of it where it is. Give what hangs from it an `MDS25DObject` whose `part` is the bell in the room's 3D scene, with a `floor_shadow`; the part is made hanging straight down, its origin anywhere. For an object of your own that moves in depth, use `MDSInDepth`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPendulum`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A great bell with an `MDSHazard` for its body, several in a row with a `phase` each, so that they swing one after another. Two that swing in DEPTH half a swing apart come by together: ride the one, hold the other, and jump across at the top.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `swing` | Swing | `Swing.SIDEWAYS` | SIDEWAYS: left and right across the screen. DEPTH: out toward the camera and in, through the play plane. |
| `reach` | float (range) | `96.0` | DEPTH: how far out of the play plane (px, to either side) what hangs from it can still be touched. |
| `angle` | float (range) | `45.0` | How far it swings to each side (degrees). |
| `period` | float (range) | `3.0` | Seconds from one side and back. |
| `between_planes` | bool | `false` | DEPTH, in a room with planes (`MDSPlane`): it swings as far as the other plane, and who gets off it is in the plane nearest to where they were carried. |
| `pixels_per_metre` | float (range) | `64.0` | With `between_planes`: how many px of its swing are a metre of a plane's `depth`. |
| `phase` | float (range) | `0.0` | Where in its swing it starts (0 the bottom, going right; 0.25 the right end; 0.5 the bottom, going left; in DEPTH out for right and in for left). |
| `swings_when` | PackedStringArray | `[]` | Conditions to swing (empty: always). Unmet, it comes to rest. |
| `when_struck` | bool | `false` | It hangs still until it is struck. |
| `struck_time` | float (range) | `14.0` | Seconds it swings after a blow, less and less toward the end. |
| `strike_at` | Vector2 | `Vector2(0, 224)` | Where it can be struck: the middle of it from this node, while it hangs still (px). |
| `strike_size` | Vector2 | `Vector2(96, 96)` | How big that is (px). |

**Signals** (Node dock > Signals, to connect): `turned(side: int)`, `passed(side: int)` (-1 left, 1 right; in DEPTH -1 in, 1 out), `struck()`, `carried_over(plane: int)`

**Struck** (`when_struck`): a weight that hangs still until the player strikes it, then swings for `struck_time` seconds and can be struck again. In DEPTH it goes away from the camera first. Near the end of its swing it is too slow to hurt anybody.

### 35g. `MDSGong`

**Is a:** `MDSGong` → `MDSSwitch` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_gong.gd`

A gong, a bell, a crystal: struck by an attack it sends out a ring that stuns every enemy it reaches. Then it has to come to rest for `time` seconds. It is an `MDSSwitch` in Mode TIMED: `flag`, when it has one, is set while it rings.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGong`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** In a fight with many enemies, for a moment to breathe: it is worth the walk to it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `reach` | float | `640.0` | How far its ring goes (px). |
| `ring_speed` | float | `1400.0` | How fast (px/s). |
| `stun_time` | float (range) | `2.5` | Seconds an enemy it reaches is stunned. |
| `stuns_bosses` | bool | `false` | Bosses are stunned too. |
| `ring_color` | Color | `Color(1, 0.85, 0.5, 0.8)` | The ring's color. |

**Signals** (Node dock > Signals, to connect): `rang()`, `reached(enemy: MDSEnemy)`

### 35h. `MDSAppears`

**Is a:** `MDSAppears` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_appears.gd`

What this node is under is only there while all of `when` is met: a reward that lies there once the fight is won, a traveller who has moved on. Until then it is not seen, can't be touched and doesn't run, and it comes and goes as the conditions change.

**Add it in Godot:** In a room scene: select the object, Scene dock > **Add Child Node** (Ctrl+A) > search `MDSAppears`.

**Use it in your game:** Under an `MDSPickup`, `when = ["flag:arena_won"]`. Enemies have `appears_when` of their own.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `when` | PackedStringArray | `[]` | The conditions: `flag:gate_open`, `item:key`, `boss:The Warden`, an ability's id, `object:Room_01/Nest`; `!` before one asks for the opposite. |

**Signals** (Node dock > Signals, to connect): `came()`, `went()`

### 35i. `MDSToppling`

**Is a:** `MDSToppling` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_toppling.gd`

Something tall at the back of the walkway that comes down across it when it is struck. It shakes for `warn_time`, falls, hits who is under it, the player and enemies alike, and then lies there: a low wall that stops what charges, and a step. Until then there is nothing in the way. An `MDSRewindable` under it lets the player stand it up again. It is not kept in the save: whoever comes back finds it standing.

Place it where it will lie: `size` is that block. In MDS 2.5D, give it an `MDS25DObject` whose `part` is the column in the room's 3D scene, made standing, its origin at the front of its foot; it topples about there, toward the camera.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSToppling`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Beside the beat of a strong enemy: lure it under, strike, and it is hurt; or let it charge at what lies there. Keep it low enough to jump over, so that it never shuts a way.

**Inspector properties** (and those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `warn_time` | float (range) | `0.35` | Seconds it shakes before it falls: the time to get out from under it. |
| `fall_time` | float (range) | `0.6` | Seconds it falls. |
| `fall_angle` | float (range) | `90.0` | How far it tips (degrees; MDS 2.5D): 90 lies level, more with its top lower than its foot. |
| `strike_size` | Vector2 | `Vector2(96, 128)` | Where it can be struck while it stands: this big, from the bottom of `size` up, in its middle. |
| `damage` | int | `1` | Damage to the player under it (0: none). |
| `enemy_damage` | int | `5` | Damage to an enemy under it (0: none). |
| `hit_height` | float | `128.0` | How high above the floor it still hits as it lands (px). |
| `camera_shake` | float (range) | `7.0` | Shakes the camera this much as it lands (px; 0: not at all). |

**Signals** (Node dock > Signals, to connect): `struck()`, `toppled()`, `stood_up()`

### 35j. `MDSSeesaw`

**Is a:** `MDSSeesaw` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_seesaw.gd`

A slab on a pivot. It tips toward who stands on it, the slower the nearer they are to the middle. Coming down hard on its high end, or striking it, throws what stands on the other: an enemy is hurt and dazed, the player goes higher than a jump. It is jumped through from below and walked past under its high end.

Place it at its pivot, low enough that its ends reach into the floor: half its length times the sine of `tilt` above it, less half its thickness. `size` is its length and thickness.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSeesaw`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Where a heavy enemy walks: wait until it stands on the low end, and jump onto the high one.

**Inspector properties** (and those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `tilt` | float (range) | `14.0` | How far it tips to each side (degrees). |
| `tip_time` | float (range) | `0.8` | Seconds from one side to the other under one player's weight at its end. |
| `rests` | int | `-1` | Which end is down with nobody on it: -1 left, 1 right, 0 as it was left. |
| `throw_height` | float | `320.0` | How high it throws at most (px). |
| `hard_landing` | float | `330.0` | A landing this fast throws (px/s); one twice as fast throws as high as it can. |
| `throw_damage` | int | `2` | Damage to an enemy it throws. |
| `throw_stun` | float | `1.2` | Seconds an enemy it threw is dazed. |

**Signals** (Node dock > Signals, to connect): `tipped(side: int)`, `threw(body: Node2D)`

### 35k. `MDSWheel`

**Is a:** `MDSWheel` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_wheel.gd`

Turns what is under it about itself, round and round: a water wheel, a mill, a paternoster of steps. Place it at the axle, and its children where they are when it stands as made. They go round with it; platforms (`MDSPlatform`) stay level, so they carry who stands on them up one side, over and down the other. Something at the axle itself (the wheel as it is seen) turns in place.

With `turns_when` it turns only while those conditions are met, and comes to rest where it is. With an `MDSAnchorable` under it the player can hold it still.

In MDS 2.5D an `MDS25DObject` (kind `none`) under a child turns the `part` of the room's 3D scene it names; under a platform the part stays level.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSWheel`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A wheel beside an `MDSCurrent`, both with the same condition: it turns while its stream runs. Leave a gap between the two, or the stream takes the player off the wheel.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `turn_time` | float (range) | `16.0` | Seconds for one turn. |
| `clockwise` | bool | `true` | Which way round: its left side goes up. Off: its right side. |
| `run_up` | float (range) | `2.0` | Seconds it takes to get up speed, and to come to rest. |
| `turns_when` | PackedStringArray | `[]` | Conditions to turn (empty: always). |
| `steps` | int | `8` | How many times in a turn it says so (`stepped`, for its creak): as many as it has buckets. |

**Signals** (Node dock > Signals, to connect): `started()`, `stopped()`, `stepped()` (one of its `steps` further, for a sound)

### 35l. `MDSTippingBasin`

**Is a:** `MDSTippingBasin` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_tipping_basin.gd`

A basin on an axle that fills, and tips over when it is full. What it held runs along the floor as an `MDSWave`: put one under it. A blow tips it early, away from who struck it, once it holds enough (`tips_from`), so the player says when, and to which side. Its rim can be stood on until it tips.

The node is the axle and the middle of its rim; `size` is the rim's width and thickness. In MDS 2.5D give it, its `water` and its `pours` an `MDS25DObject` each, with a `part` of the room's 3D scene.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSTippingBasin`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Over a hall where enemies walk. With a long `full_time` it waits for the player's blow; with a short one it tips by itself, again and again. Keep the wave's `run` short of a door, or it carries the player through.

**Inspector properties** (and those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `fill_time` | float (range) | `9.0` | Seconds until it is full. |
| `starts_at` | float (range) | `0.5` | How full it is at first (0 to 1). |
| `fills_when` | PackedStringArray | `[]` | Conditions to fill (empty: always). |
| `full_time` | float (range) | `1.2` | Seconds it trembles, full, before it tips by itself. |
| `tips` | Tips | `Tips.AWAY` | Which side it tips to. AWAY: away from the blow; by itself to the side it tipped to last. |
| `tip_angle` | float (range) | `100.0` | How far it tips (degrees). |
| `tip_time` | float (range) | `0.45` | Seconds it tips. |
| `tips_from` | float (range) | `0.3` | A blow tips it from this full on (0 to 1). |
| `pour_time` | float (range) | `1.1` | Seconds it stays over. |
| `bowl` | float | `64.0` | How deep it is under its rim (px): there it can be struck. |
| `water` | NodePath | `NodePath()` | What rises in it as it fills, placed where it is when it is full. |
| `water_rise` | float | `40.0` | How far that rises (px). |
| `pours` | NodePath | `NodePath()` | What is seen only while it runs out, over its right lip as made. |

**Signals** (Node dock > Signals, to connect): `filled()`, `tipped(side: int)`, `righted()`

### 35m. `MDSWave`

**Is a:** `MDSWave` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_wave.gd`

A wave that runs along the floor when it is sent, as far as `run` or to the first wall. It knocks enemies off their feet, hurts and dazes them, and carries the player along unhurt, faster than they run. Bosses are not moved by it. An `MDSTippingBasin` sends the one under it; other game code calls `send(from, side)`.

Until it is sent, and after, it isn't there. In MDS 2.5D an `MDS25DObject` under it names the `part` that is seen of it: made running to the right, where the node is placed, its foot on the floor.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSWave`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Under an `MDSTippingBasin`, on the floor below it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(112, 72)` | Its length and height (px). |
| `run` | float (range) | `480.0` | How far it runs (px). |
| `speed` | float (range) | `430.0` | How fast (px/s). |
| `climbs` | float (range) | `20.0` | The highest step it runs over (px); a higher one stops it. |
| `enemy_damage` | int | `3` | Damage to an enemy it knocks over (0: only dazed). |
| `stun` | float | `1.6` | Seconds an enemy it knocked over is dazed. |
| `throw_height` | float | `56.0` | How high it throws an enemy (px). |
| `carries_player` | bool | `true` | It takes the player along. |

**Signals** (Node dock > Signals, to connect): `sent(side: int)`, `ended()`, `knocked_over(enemy: MDSEnemy)`

### 35n. `MDSSwingGate`

**Is a:** `MDSSwingGate` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_swing_gate.gd`

A gate on a post between two planes of the room (`MDSPlane`): it shuts the way in one of them and leaves it open in the other. A blow swings it round its post into the other plane, away from who struck it: what was shut is open. On its way it knocks enemies aside and pushes the player out of its way unhurt. Shut, it stops what charges, and it can be stood on.

The node is the foot of its post. One of its two planes is always open, so it never shuts anybody in. With a `flag` the save keeps which. In MDS 2.5D an `MDS25DObject` under it turns its `part` about the upright: make it shut in the plane it starts in, its origin at the post's foot.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSwingGate`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** In a room with planes, with an enemy behind it: the blow that opens the way strikes the enemy too.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `planes` | Vector2i | `Vector2i(0, 1)` | The two planes it swings between: the one in front, and the one behind. |
| `starts` | int | `0` | Which of them it shuts at first: the first or the second. |
| `size` | Vector2 | `Vector2(24, 256)` | How thick it is, and how high (px). |
| `leaf` | float | `128.0` | How long its leaf is (px): so far to the side it reaches as it swings by. |
| `swing_time` | float (range) | `0.6` | Seconds it swings. |
| `sweeps` | Sweeps | `Sweeps.AWAY` | The side it sweeps. AWAY: away from the blow. |
| `swings_when` | PackedStringArray | `[]` | Conditions to swing (empty: always). |
| `flag` | String | `""` | The story flag that keeps which of its planes it shuts, 0 or 1 (empty: it isn't kept). |
| `enemy_damage` | int | `3` | Damage to an enemy it hits (0: only dazed and pushed). |
| `stun` | float | `1.0` | Seconds an enemy it hit is dazed. |
| `push` | float | `520.0` | How fast it knocks what is in its way aside (px/s). |

**Signals** (Node dock > Signals, to connect): `struck(side: int)`, `shut(plane: int)`, `shoved(enemy: MDSEnemy)`

### 35o. `MDSTurntable`

**Is a:** `MDSTurntable` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_turntable.gd`

Turns what is under it flat, about its upright, out of the play plane and back into it on the other side: the hand of a great dial, a crane's arm, a bridge on a pivot. Its platforms (`MDSPlatform`) carry who stands on them from one gallery to the other and wait there to be stepped on and off. On the way nobody in the play plane can step on them.

Place it at its axle, and its children on one side of it, where they are when it waits there. What is placed at the axle itself (the hand as it is seen) turns in place. With an `MDSAnchorable` under it the player can hold it still. In an area that is a ring (area value `ring`) it turns in a true circle there.

In MDS 2.5D an `MDS25DObject` (kind `none`) under a child turns the `part` of the room's 3D scene it names: make it as it is when it waits on the side the children are placed on, its origin at the axle.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSTurntable`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Between two galleries of the same height. Keep solid ground out of the way between them: that still stops a rider.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `way` | Way | `Way.BEHIND` | How it goes over to the other side. BEHIND: behind the play plane, and back the same way. BEFORE: in front of it, and back. ROUND: over behind it, and on round before it. |
| `turn_time` | float (range) | `7.0` | Seconds from one side to the other. |
| `wait_time` | float (range) | `2.5` | Seconds it waits on each side. |
| `axle_depth` | float | `0.0` | How deep its axle is (px; - behind the play plane, + before it). |
| `reach` | float (range) | `72.0` | How far out of the play plane (px) its platforms can still be stepped on. |
| `lift` | float (range) | `8.0` | How far (px) it lifts itself as it sets off, and sets itself down again at the end: who rides stands on it then, and not on the edge of the gallery beside it too, which would keep them there. |
| `turns_when` | PackedStringArray | `[]` | Conditions to turn (empty: always). Unmet, it goes on to the side it is on its way to, and waits. |

**Signals** (Node dock > Signals, to connect): `set_off(side: int)`, `arrived(side: int)` (-1 left, 1 right)

### 35p. `MDSGeyser`

**Is a:** `MDSGeyser` → `MDSCurrent` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_geyser.gd`

A column of water, steam or air that shoots up when it is struck, stands for a while and goes down again. It lifts the player to its top, where they can jump as from the ground, and throws enemies off their feet as it comes. With `every` it also comes by itself. A geyser that is a child of another comes along with it: the other jets of the same fountain.

`size` is the column at its full height, centred on the node; its bottom is the ground it comes out of. `runs_when` are its conditions to come. See `MDSCurrent` for what it has from there (`flow`, `strength`...).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGeyser`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Under a ledge that is too high to jump to, or where enemies walk. What strikes it is the box `strike_size` at `strike_at`; a `strike_size` of 0 can't be struck.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `warn_time` | float (range) | `0.35` | Seconds from the blow until it comes. |
| `rise_time` | float (range) | `0.35` | Seconds it takes to its full height. |
| `stands` | float (range) | `3.2` | Seconds it stands. |
| `rest_time` | float (range) | `1.5` | Seconds until it can be struck again. |
| `every` | float (range) | `0.0` | It comes by itself this many seconds after the last time (0: only when it is struck). |
| `strike_at` | Vector2 | `Vector2(0, 144)` | Where it can be struck: the middle of that from the node (px). |
| `strike_size` | Vector2 | `Vector2(96, 96)` | How big that is (px; 0: it can't be struck). |
| `enemy_damage` | int | `3` | Damage to an enemy it throws (0: it isn't hurt). |
| `stun` | float | `1.8` | Seconds an enemy it threw is dazed. |
| `throw_height` | float | `200.0` | How high it throws an enemy (px). |

**Signals** (Node dock > Signals, to connect): `struck()`, `erupted()`, `ended()`, `threw(enemy: MDSEnemy)`, and `started()`, `stopped()` of `MDSCurrent`

### 35q. `MDSSpringboard`

**Is a:** `MDSSpringboard` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_springboard.gd`

A bough, a plank or a diving board: it bends under who comes onto it and throws them up. Enemies too, and they are hurt and dazed by it. Holding down keeps the player on it.

`fixed_at` is where it is held (px from its middle, + to the right); it bends about that point. The room check counts the height it throws to.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSpringboard`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Below a ledge, `throw_height` a little more than the way up. With `throw_aside` it throws to one side as well.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `throw_height` | float (range) | `320.0` | How high it throws (px). |
| `throw_aside` | float | `0.0` | How fast it throws to the side (px/s; + right, 0: straight up). |
| `fixed_at` | float | `-96.0` | Where it is fixed: this far from its middle (px; - left). |
| `bends` | float (range) | `11.0` | How far it bends (degrees). |
| `bend_time` | float (range) | `0.4` | Seconds it takes to bend. |
| `swing_time` | float (range) | `1.1` | Seconds it swings after a throw, less and less. |
| `throw_damage` | int | `2` | Damage to an enemy it throws. |
| `throw_stun` | float | `1.2` | Seconds an enemy it threw is dazed. |

**Signals** (Node dock > Signals, to connect): `bent()`, `threw(body: Node2D)`

### 35r. `MDSBellJar`

**Is a:** `MDSBellJar` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_bell_jar.gd`

A great glass bell, a cage or a bucket that hangs by a cord. The player cuts the cord, or strikes the thing itself, and it drops: over an enemy it is a cage, over the player it is cover from shots, and the player walks out of it freely. A blow on it with somebody inside bursts it, and that hurts them. After a while it goes up again. What is too big for it (a boss, for one) bursts it at once.

The node is the middle of its rim, where it hangs. `cord_at` is where its cord can be struck, from there: a post beside it, for one.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSBellJar`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Over a spot where enemies walk or shoot, its cord a few steps away. It never shuts the player in or out.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(144, 160)` | How wide and high it is inside (px). |
| `delay` | float (range) | `0.15` | Seconds from the blow until it drops. |
| `falls` | float (range) | `2200.0` | How fast it falls (px/s²). |
| `stands` | float (range) | `9.0` | Seconds it stands, before it is drawn up again. |
| `rise_time` | float (range) | `2.2` | Seconds it takes to be drawn up. |
| `mends_after` | float (range) | `12.0` | Seconds until a new one hangs there when it has burst. |
| `drops_when` | PackedStringArray | `[]` | Conditions to drop (empty: always). |
| `cord_at` | Vector2 | `Vector2.ZERO` | Where its cord is tied down, and can be cut too (px from the node; 0, 0: nowhere). |
| `cord_size` | Vector2 | `Vector2(48, 96)` | How big that is (px). |
| `landing_damage` | int | `1` | Damage to an enemy it catches (0: none). |
| `burst_damage` | int | `6` | Damage to who is in it, or to what broke it, as it bursts. |
| `burst_particles` | String | `"crystal_shards"` | The particles that fly as it bursts ([constant MDSHitParticles.PARTICLES]). |

**Signals** (Node dock > Signals, to connect): `cut()`, `landed(caught: int)`, `burst()`, `hung()`

### 35s. `MDSRoller`

**Is a:** `MDSRoller` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_roller.gd`

A garden roller, a barrel or a millstone: a blow sends it rolling away from who struck it. It runs enemies over, dazes them, and stops by itself, at a wall or before an edge. Then it stands there as cover and as a step. The player is pushed along by it, unhurt. It never moves by itself.

`rolls` is the child that turns as it goes (the drum); what is under the roller itself (a frame, a handle) stays upright.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRoller`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** On a floor where enemies come from both sides. Low enough to be jumped over, so that it never stands in the way.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `speed` | float (range) | `620.0` | How fast it sets off (px/s). |
| `slows` | float (range) | `330.0` | How soon it runs out (px/s²). |
| `rolls` | NodePath | `NodePath()` | What turns as it rolls. |
| `moves_when` | PackedStringArray | `[]` | Conditions to be moved (empty: always). |
| `enemy_damage` | int | `5` | Damage to an enemy it runs into. |
| `stun` | float | `1.6` | Seconds an enemy it hit is dazed. |
| `throw_height` | float | `90.0` | How high it throws an enemy (px). |

**Signals** (Node dock > Signals, to connect): `struck(side: int)`, `stopped()`, `ran_over(enemy: MDSEnemy)`

### 36. `MDSTimeLoop`

**Is a:** `MDSTimeLoop` → `MDSRewindable` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_time_loop.gd`

Someone or something stuck in the same few seconds. The player breaks the loop with the `rewind` ability (Y, gamepad right stick press) in its last `window` seconds, when a ring shows over it. With `hits` 0 each rewind in time ends a stage; with more, it hangs open for `open_time` seconds and must be hit that often. After the last stage it is free for good and `flag` is set.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSTimeLoop`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Give a clip of the room's 3D scene `moment_flag` as its flag: it plays in the last moment and flies back as the loop starts again. An `MDSHazard` with control FLAG on `end_flag` hurts as the loop ends (a slam). Open the way with `flag:<flag>`.

**Inspector properties** (and `flag`, `requires`, `reach`, `show_mark`, `mark_color` as for `MDSRewindable`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `loop_times` | PackedFloat32Array | `[3.0]` | Seconds of its loop, one for each stage. |
| `window` | float | `0.8` | The last seconds of the loop, in which it can be rewound. |
| `runs_when` | PackedStringArray | `[]` | Conditions for it to run at all. |
| `moment_flag` | String | `""` | Set in the last `window` seconds of each loop. |
| `end_flag` | String | `""` | Set for `end_time` seconds as a loop ends by itself. |
| `end_time` | float | `0.25` | See `end_flag`. |
| `caught_flag` | String | `""` | Set while it is caught. |
| `stage_flag` | String | `""` | Counts the stages that ended. |
| `open_time` | float | `4.0` | Seconds it stays caught. |
| `hits` | int | `0` | Hits that end a stage while it is caught (0: rewinding it is enough). |
| `hit_size` | Vector2 | `Vector2(96, 96)` | Where it can be hit, centred on the node. |

**Signals** (Node dock > Signals, to connect): `restarted()`, `caught()`, `struck(left: int)`, `stage_ended(stage: int)`, `freed()`

### 37. `MDSMovingPlatform`

**Is a:** `MDSMovingPlatform` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_moving_platform.gd`

A platform that moves along a route: `points` (offsets from where it is placed), or the curve of the `Path2D` that `path` names. PING_PONG goes to the last point and back, LOOP goes round and back to the first, ONCE goes to the last point and stays there (a step that rises when a puzzle is solved). It waits `wait` seconds at each end (LOOP: at the first point). `start`: ALWAYS moves from the start, ON_TOUCH once the player stands on it, ON_CONDITION once `condition` is met (a switch's `flag:lever_1`, an ability, an item). The player rides it. The Room view draws its route with a handle on each point to drag; the room check counts it as a floor at its ends and along its route.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMovingPlatform`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A lift across a gap, a platform that rises once a lever is pulled (`start` ON_CONDITION, `condition` `flag:lever_1`), or one that sets off when stood on (ON_TOUCH).

**Inspector properties** (plus those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `points` | PackedVector2Array | `PackedVector2Array(0, 0, 192, 0)` | The route: points (px) from where it is placed, in the room's axes. The first is usually (0, 0). |
| `path` | NodePath | `NodePath("")` | A `Path2D` whose curve is the route instead of `points` (from where the platform is placed). |
| `mode` | Mode | `Mode.PING_PONG` | PING_PONG goes to the last point and back; LOOP goes round to the first; ONCE stays at the last point. |
| `speed` | float | `80.0` | Speed along the route (px/s). |
| `wait` | float | `0.5` | Seconds it waits at each end (LOOP: at the first point). |
| `start` | Start | `Start.ALWAYS` | When it starts moving: ALWAYS, ON_TOUCH (once stood on) or ON_CONDITION. |
| `condition` | String | `""` | ON_CONDITION: an MDS condition, such as `flag:lever_1`, `dash` or `item:red_key`. |

**Signals** (Node dock > Signals, to connect): `arrived`

### 38. `MDSCrumblingPlatform`

**Is a:** `MDSCrumblingPlatform` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_crumbling_platform.gd`

A platform that crumbles: stood on, it shakes for `shake_time` seconds, then breaks (it can't be stood on and only its outline shows) and comes back `respawn_time` seconds later, once the player is clear of it (0: not until the room loads again). Nothing is saved. The room check counts it as a floor: it is whole when the room loads.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCrumblingPlatform`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `shake_time` | float | `0.5` | Seconds it shakes once stood on before it breaks. |
| `respawn_time` | float | `3.0` | Seconds until it comes back after breaking (0: not until the room loads again). |

**Signals** (Node dock > Signals, to connect): `crumbled`, `restored`

### 39. `MDSSpring`

**Is a:** `MDSSpring` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_spring.gd`

A spring pad on the floor: the player who lands or walks on it is launched `height` px up, with the gravity of its `MDSMovementConfig` (`launch_velocity`), so the rise is the one the Inspector's jump preview shows for a jump that high. Holding jump at the top carries it a little higher, as for a jump. The launch gives back air jumps and air dashes. The node stands on the floor (its origin is the middle of its bottom). The room check counts it as an extra jump of `height`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSpring`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `height` | float | `320.0` | How high it launches the player (px above it). |
| `size` | Vector2 | `Vector2(48, 16)` | Its size (px); it stands on its bottom middle. |
| `color` | Color | `Color(0.85, 0.45, 0.35)` | The colour it is drawn in. |

**Signals** (Node dock > Signals, to connect): `launched`

### 40. `MDSElevator`

**Is a:** `MDSElevator` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_elevator.gd`

An elevator inside one room: a platform that travels between its `stops` (offsets from where it is placed; it starts at the first). Standing on it, the player presses interact to ride to the next stop (after the last, back to the first). With `call_switches`, each stop has a call switch beside it (`call_offset`): interact there brings the elevator. Code calls `go_to_stop` with a stop's index or name (`stop_names`). A shaft that crosses rooms keeps using vertical gates.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSElevator`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `stops` | PackedVector2Array | `PackedVector2Array(0, 0, 0, -256)` | Its stops (px) from where it is placed, in the room's axes. It starts at the first. |
| `stop_names` | PackedStringArray | `PackedStringArray()` | The stops' names, in the order of `stops`, for `go_to_stop`. |
| `speed` | float | `140.0` | Speed between stops (px/s). |
| `call_switches` | bool | `true` | Each stop gets a call switch beside it. |
| `call_offset` | Vector2 | `Vector2(-96, -16)` | Where a stop's call switch stands, from the elevator at that stop (px). |
| `prompt` | String | `"Ride"` | Shown over it while the player stands on it. |
| `call_prompt` | String | `"Call"` | Shown over a call switch while the player is at it. |

**Signals** (Node dock > Signals, to connect): `arrived`, `departed`

### 41. `MDSFallingPlatform`

**Is a:** `MDSFallingPlatform` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_falling_platform.gd`

A platform that drops: `delay` seconds after the player lands on it, it falls (speeding up to `max_fall_speed`) for `fall_distance` px, carrying whoever stands on it, then vanishes, and is back in its place `respawn_time` seconds later (0: not until the room loads again). Nothing is saved.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSFallingPlatform`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `delay` | float | `0.4` | Seconds between landing on it and its fall. |
| `fall_acceleration` | float | `1400.0` | How fast it speeds up (px/s²). |
| `max_fall_speed` | float | `700.0` | The fastest it falls (px/s). |
| `fall_distance` | float | `640.0` | How far it falls before it vanishes (px). |
| `respawn_time` | float | `3.0` | Seconds until it is back (0: not until the room loads again). |

**Signals** (Node dock > Signals, to connect): `fell`, `restored`

### 42. `MDSTimedPlatform`

**Is a:** `MDSTimedPlatform` → `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_timed_platform.gd`

A platform that appears and vanishes on a cycle: there for `on_time` seconds, gone for `off_time`, starting `phase` seconds into the cycle (give a row of them phases a step apart for a run of disappearing blocks). It blinks for `warn_time` seconds before it vanishes. With a `condition`, it follows that instead: there while it is met (a switch's `flag:lever_1`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSTimedPlatform`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties** (plus those of `MDSPlatform`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `on_time` | float | `2.0` | Seconds it is there in each cycle. |
| `off_time` | float | `2.0` | Seconds it is gone in each cycle. |
| `phase` | float | `0.0` | Seconds into the cycle it starts at. |
| `warn_time` | float | `0.5` | Seconds it blinks before vanishing. |
| `condition` | String | `""` | When set, it is there while this MDS condition is met (no cycle). |

**Signals** (Node dock > Signals, to connect): `appeared`, `vanished`

### 43. `MDSConveyor`

**Is a:** `MDSConveyor` → `StaticBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_conveyor.gd`

A conveyor belt: solid ground of `size` (centred on the node) that carries what stands on it at `speed` px/s (positive: to the right), through the body's constant velocity, so the player walks faster one way and slower the other. `running` stops and starts it (for a switch: `switched.connect(func(on): belt.running = on)`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSConveyor`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `speed` | float | `120.0` | How fast it carries what stands on it (px/s; positive: to the right). |
| `running` | bool | `true` | Off: it stops and carries nothing. |
| `size` | Vector2 | `Vector2(192, 24)` | Its size (px), centred on the node. |
| `color` | Color | `Color(0.32, 0.33, 0.36)` | The colour it is drawn in. |

### 44. `MDSPlatform`

**Is a:** `MDSPlatform` → `AnimatableBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_platform.gd`

A platform the player stands on: a body of `size`, centred on the node, on the world layer. `one_way`: jumped through from below and dropped through with down + jump; otherwise solid. Placed as it is, it is a still platform; `MDSMovingPlatform`, `MDSCrumblingPlatform`, `MDSTimedPlatform`, `MDSFallingPlatform` and `MDSElevator` build on it. It moves as an `AnimatableBody2D` synced to physics, so a player standing on it rides along. The room check asks `room_check_floors` where it can be stood on.

Under an `MDSPendulum` that swings in DEPTH it is solid only while it is near the play plane, or while it carries somebody (`riders`): they go out and in with it.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPlatform`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(96, 16)` | Its size (px), centred on the node. |
| `one_way` | bool | `true` | Jumped through from below (and dropped through with down + jump). Off: solid on every side. |
| `solid_when` | PackedStringArray | `[]` | It is there only while all of these are met (`flag:hands_set`, an ability, an item). Empty: always. |
| `color` | Color | `Color(0.55, 0.5, 0.42)` | The colour it is drawn in. |
| `surface` | StringName | `&""` | What it is made of, for the player's steps on it (`MDSSoundBank.DEFAULT_EVENTS`): ice, wood, metal... Empty: nothing special. |

### 45. `MDSLoreTablet`

**Is a:** `MDSLoreTablet` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_lore_tablet.gd`

An ancient stone tablet that can be inspected by the player. Reading it adds a Journal entry (flag `journal_<tablet_id>`) containing its title and text, and presents the lore through the game's `MDSDialogueBox` (or a toast).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSLoreTablet`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `tablet_id` | String | `""` | _(not documented)_ |
| `title` | String | `""` | _(not documented)_ |
| `text` | String (multiline) | `""` | _(not documented)_ |
| `voice` | AudioStream |  | The text read aloud, as `MDSDialogueLine.voice`. |
| `prompt` | String | `"Inspect"` | _(not documented)_ |
| `size` |  | `Vector2(32, 48)` | _(not documented)_ |
| `tablet_color` |  | `Color(0.6, 0.62, 0.65)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `read_tablet`

### 46. `MDSMapPickup`

**Is a:** `MDSMapPickup` → `MDSPickup` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_map_pickup.gd`

The map of an area, to pick up: taking it shows every room of `area` on the map, dimmed until visited (`MDSWorldGame.map_area`), and it is gone for good. Empty `area`: the area of the room it is in. It counts as an item toward completion (`MDSCollectibles`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMapPickup`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** One per area, somewhere near its entrance, like Super Metroid's map stations or a map you find on the floor. The pause menu's map then shows the area's rooms before the player has been in them.

**Inspector properties** (plus those of `MDSPickup`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `area` |  | `""` | The area whose map it is (as named on the world map). Empty: the area it lies in. |

### 47. `MDSMapStation`

**Is a:** `MDSMapStation` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_map_station.gd`

A map board in the world: pressing interact at it shows the map of `area` (empty: the area of the room it is in) and, with `open_map`, opens the pause menu on the map. It can be used again (it stays), unlike an `MDSMapPickup`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMapStation`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `area` |  | `""` | The area whose map it shows (as named on the world map). Empty: the area it stands in. |
| `open_map` |  | `true` | Opens the pause menu on the map after using it. |
| `prompt` |  | `"Read map"` | _(not documented)_ |
| `size` |  | `Vector2(48, 56)` | _(not documented)_ |
| `board_color` |  | `Color(0.72, 0.6, 0.4)` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `used`

### 48. `MDSCorpse`

**Is a:** `MDSCorpse` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_corpse.gd`

Where the player last died, holding the currency it carried (death penalty CORPSE, like Hollow Knight's shade). `MDSGameplay` places it when the room of `MDSGameplay.corpse` loads; touching it gives the currency back (`MDSGameplay.recover_corpse`). Dying again before that loses it. Not saved by itself: the kit's save keeps `ext.gameplay.corpse`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCorpse`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `currency` | int | `0` | The currency it holds (shown over it). |
| `radius` | float | `22.0` | _(not documented)_ |
| `color` |  | `Color(0.62, 0.66, 0.95)` | _(not documented)_ |
| `bob_time` | float | `2.4` | Seconds a full bob up and down takes. |

**Signals** (Node dock > Signals, to connect): `recovered(amount: int)`

## 3. Combat

How hits are made, taken and felt.

### 49. `MDSAttackController`

**Is a:** `MDSAttackController` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_attack_controller.gd`

The player's attacks, a child of `MDSPlayer`: they run alongside its movement (it can attack while running and jumping), each by its `MDSAttackData` frame data at 60 fps (startup, active, recovery) with one `MDSHitbox` placed in front, above or below.

- `attack`: the ground combo (`ground_combo`, 3 hits; the next one follows when pressed during the recovery and listed in `MDSAttackData.cancel_into`), the air combo (2 hits), up with `move_up` held, down in the air with `move_down` held. A down hit on an enemy, a hazard or a breakable bounces the player up (pogo).
- Hold `attack` for `charge_time` with the `charge_attack` ability: the charged attack on release.
- `special`: the `spell` (an `MDSProjectile`), costing its mana.
- `throw` with the `throw` ability: the weapon that comes back (`throw_weapon`, an `MDSReturningWeapon`, hitting with `throw_attack`), aimed with the direction held; one is out at a time.
- With the `super_attack` ability every attack also breaks `reinforced` breakables; with `parry`, an attack pressed within `parry_window` of being hit blocks the hit and stuns the attacker. Hits give mana (`mana_per_hit`), freeze the game a moment (hit-stop) and shake the camera a little.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSAttackController` to set its properties.

**Use it in your game:** The player's attacks (a child of `MDSPlayer`): a 3-hit ground combo, air combo, up and down attacks (down = pogo), charge attack, spell (`special`) and parry. Replace the default combos by filling `ground_combo`, `air_combo`... with `MDSAttackData` resources.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `ground_combo` | Array[MDSAttackData] | `[]` | _(not documented)_ |
| `air_combo` | Array[MDSAttackData] | `[]` | _(not documented)_ |
| `up_attack` | MDSAttackData |  | _(not documented)_ |
| `down_attack` | MDSAttackData |  | _(not documented)_ |
| `charge_attack` | MDSAttackData |  | _(not documented)_ |
| `spell` | MDSAttackData |  | _(not documented)_ |
| `pogo_velocity` | float | `520.0` | Upward speed of a pogo bounce. |
| `mana_per_hit` | int | `3` | _(not documented)_ |
| `charge_time` | float | `0.6` | _(not documented)_ |
| `parry_window` | float | `0.12` | _(not documented)_ |
| `throw_attack` | MDSAttackData |  | The returning throw's damage and knockback (`throw` ability). |
| `throw_weapon` | PackedScene |  | Your own `MDSReturningWeapon` scene for the throw; empty, a spinning blade drawn in code. |
| `blocked_states` | PackedStringArray | `["Locked", "Rest", "Dead", "Hurt", "LedgeGrab", "LedgeClimb", "Climb", "Grapple", "Swing", "WallRun", "Slide", "Dash", "AirDash", "GroundPound", "Swim"]` | States the player can't attack in. |

**Signals** (Node dock > Signals, to connect): `attack_started(attack: MDSAttackData)`, `attack_ended(attack: MDSAttackData)`, `hit(target: Node, info: MDSDamageInfo)`, `parried(info: MDSDamageInfo)`, `weapon_thrown(weapon: MDSReturningWeapon)`, `spell_cast(attack: MDSAttackData)`

### 50. `MDSAttackData`

**Is a:** `MDSAttackData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_attack_data.gd`

One attack: its damage, its timing in frames at 60 fps (startup, then the hitbox is active, then recovery) and what it can follow into (`cancel_into`: attack ids, for combos). `breaks` lists the `MDSBreakable` kinds it breaks (`wall`, `cracked_floor`, `reinforced`...).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSAttackData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSAttackData**).

**Use it in your game:** One attack's damage, knockback, hit-stop and frame data (startup, active, recovery frames at 60 fps), its hitbox size and offset, what breakables it `breaks`, and what it can `cancel_into` (combos).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `"slash"` | _(not documented)_ |
| `damage` | int | `1` | Damage per hit. |
| `damage_type` | String | `"physical"` | physical, fire, ice, shock, void, environment (or any name resistances use). |
| `knockback` |  | `Vector2(220, -140)` | Push given to what it hits: x away from the attacker, y up (negative). |
| `hitstop_ms` | int | `60` | How long the game freezes when it lands (ms; see the hit-stop feel setting). |
| `startup_frames` | int | `3` | Frames before the hitbox is active (60 fps). |
| `active_frames` | int | `5` | Frames the hitbox hits. |
| `recovery_frames` | int | `10` | Frames after, before the next attack (combos cancel here). |
| `cancel_into` | PackedStringArray | `[]` | Attacks it can be cancelled into during its recovery, for combos. |
| `breaks` | PackedStringArray | `["wall"]` | Breakable kinds it breaks. |
| `direction` | Direction | `Direction.FORWARD` | FORWARD, UP or DOWN (pogo). |
| `hitbox_size` |  | `Vector2(56, 40)` | The hitbox, from the attacker's middle, facing right (mirrored when facing left). |
| `hitbox_offset` |  | `Vector2(40, 0)` | _(not documented)_ |
| `mana_cost` | int | `0` | Mana it costs (spells). |
| `projectile` | PackedScene |  | Fired as well as the hitbox (spells, sub-weapons): an `MDSProjectile` scene. |
| `one_hit_per_target` | bool | `true` | Hits each target once per swing. |
| `swing_fx` | String | `""` | The effect played as it swings (an `MDSAttackFX.EFFECTS` id): empty picks one by how it goes (`MDSAttackFX.swing_for`), "none" plays none. |
| `hit_fx` | String | `""` | The effect played where it hits: empty picks one by its damage type (`MDSAttackFX.hit_for`), "none" plays none. |
| `swing_sound` | MDSSoundEvent |  | The sound as it swings (empty: the bank's `attack_swing`; see `MDSSfx`). |
| `hit_sound` | MDSSoundEvent |  | The sound where it lands (empty: the bank's `attack_hit`). |
| `fx_color` | Color | `Color(0, 0, 0, 0)` | The hot middle of its effects and particles (transparent: the team's, or the effect's own; see `MDSAttackFX.colors_for`)... |
| `fx_glow` | Color | `Color(0, 0, 0, 0)` | ...and the light round it. |
| `fx_intensity` | float (range) | `1.0` | How strongly its effects glow (their shaders' intensity: 1 as they are). |
| `hit_particles` | String | `""` | The particles flying off what it hurts (`MDSHitParticles.PARTICLES`): empty, the hurt one's own or picked by the damage type (`MDSHitParticles.particles_for`); "none", none. |
| `particle_palette` |  | `PackedColorArray()` | Their colors: each particle one of them, picked at random (one: all of it; empty: as they would be). A hurtbox's own win. |
| `particle_glow` | float (range) | `-1.0` | How strongly they glow: 0 not at all, 1 glowing, more brighter; less than 0, as they would. |
| `particle_size` | float (range) | `1.0` | How big each of them is: 1 as they are, 2 twice as big (times the hurtbox's `MDSHurtbox.particle_size`). |
| `status` | MDSStatusEffect |  | A status it puts on what it hurts (`MDSStatusEffect`: poison, burn, freeze, slow...). |
| `status_chance` | float | `1.0` | The chance (0 to 1) a hit applies `status`. |

### 51. `MDSHealth`

**Is a:** `MDSHealth` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_health.gd`

Health of the player, an enemy, a boss or a breakable: a child of it. Hits come through its `MDSHurtbox` (`apply_damage`), from MDS's environment effects (lava, steam vents, rockfall call `mds_environment_hurt` or `take_damage` on the body, which forward here) and from scripts. A hit does `max(1, round(amount * resistance(type) * multiplier) - defense)`, then makes the owner invulnerable for `iframe_time` seconds and flashes its look white.

It also holds statuses (`MDSStatusEffect`, `apply_status`): poison and burn hurt a little every tick, slow and freeze change how its owner moves (`get_speed_factor`, `is_frozen`), and the owner is tinted while one lasts. A hit carrying a status (`MDSDamageInfo.status`) applies it. They end on death and `revive`.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSHealth` to set its properties.

**Use it in your game:** Health of anything that can be hurt: player, enemy, boss. Reads `stats`; `iframe_time` (0.8 s on the player) makes it invulnerable after a hit. Signals `damaged`, `healed`, `died` and `health_changed` are what you connect to for effects and UI.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `stats` | MDSCombatStats |  | Its maximum health, defense and resistances. Empty: 5 health, no defense. |
| `iframe_time` | float | `0.8` | Seconds of invulnerability after a hit (0: none, enemies usually). |
| `flash_on_hit` | bool | `true` | Flash the look white on a hit (`visual`, with the hit-flash shader). |
| `visual` | CanvasItem |  | What flashes. Empty: the owner's "Visual" child, else the owner. |
| `invulnerable` | bool | `false` | Takes no damage at all (debug, cutscenes). |
| `damage_taken_multiplier` | float | `1.0` | Damage taken is multiplied by this (the options' assist mode sets it on the player). |

It also holds statuses (`MDSStatusEffect`, `apply_status`, `has_status`, `remove_status`, `clear_statuses`): poison and burn hurt every tick with no invulnerability, slow and freeze change how the owner moves (`get_speed_factor`, `is_frozen`), and the owner is tinted while one lasts. They end on death and `revive`.

**Signals** (Node dock > Signals, to connect): `damaged(info: MDSDamageInfo)`, `healed(amount: int)`, `died`, `health_changed(current: int, max: int)`, `status_applied(effect: MDSStatusEffect)`, `status_ended(effect: MDSStatusEffect)`, `statuses_changed`

### 52. `MDSStatusEffect`

**Is a:** `MDSStatusEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_status_effect.gd`

A status that lasts a while: poison or burn hurt a little every tick, slow cuts speed, freeze holds still. `MDSHealth.apply_status` puts one on the player, an enemy or a boss, scaled by its resistance to `damage_type` (`MDSCombatStats.resistances`: 0 is immune, 2 doubles the ticks). An `MDSAttackData`'s `status` and an `MDSHazard`'s `status` apply one when they hit. Statuses end at a bench, on death and with `MDSCureEffect`. The target is tinted and gets particles while one lasts, and the HUD shows the player's with their time left.

The built-ins (`poison`, `burn`, `freeze`, `slow`) are in `gameplay/data/status/`; `MDSStatusEffect.preset(id)` makes them in code.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSStatusEffect` > Save as `.tres`. Then drag the file onto an attack's or a hazard's `status`.

**Use it in your game:** A swamp that poisons (an `MDSHazard` with `status`), a fire sword that burns (an `MDSAttackData` with `status` and `status_chance`), an ice boss that slows or freezes. Give enemies a resistance of 0 to make them immune.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `"poison"` | Its id: `MDSHealth.has_status`, `MDSCureEffect`, the sound played. |
| `display_name` | String | `""` | Its name on the HUD (translated). Empty: the id. |
| `damage_type` | String | `"poison"` | The resistance that scales it (and that makes a target immune at 0). |
| `damage_per_tick` | int | `1` | Damage every `tick_interval` seconds (0: none, as for slow and freeze). No invulnerability and no hurt reaction come with a tick. |
| `tick_interval` | float | `1.0` | Seconds between ticks. |
| `duration` | float | `4.0` | Seconds it lasts. |
| `speed_factor` | float | `1.0` | Speed while it lasts (1: unchanged, 0.5: half speed): the player's running and an enemy's moves. |
| `freeze` | bool | `false` | Holds the target still while it lasts: the player's input is locked, an enemy's moves stop. |
| `stacking` | Stacking | `Stacking.REFRESH` | Applied again: REFRESH starts its time over, EXTEND adds its time, STACK adds a stack (each hurts as much again, up to `max_stacks`), IGNORE does nothing. |
| `max_stacks` | int | `3` | The most stacks (STACK). |
| `tint` |  | `Color(0.55, 1.0, 0.45, 0.6)` | The colour the target is tinted while it lasts (alpha: how strongly). |
| `icon` | Texture2D |  | Shown on the HUD with its time left. Empty: a square of `tint`. |
| `particles` | PackedScene |  | Particles around the target while it lasts. Empty: small motes of `tint`, with `show_particles`. |
| `show_particles` | bool | `true` | Show the default motes when `particles` is empty. |
| `sound_event` | StringName | `&""` | The sound event played when it lands on the player (`MDSSfx`). Empty: `status_<id>`. |

### 53. `MDSHitbox`

**Is a:** `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_hitbox.gd`

What hits: an Area2D with a collision shape that, while `active`, hits the `MDSHurtbox`es of the other team it overlaps with its `attack`. A PLAYER hitbox (an attack) is on the `player_hitbox` layer and finds `enemy_hurtbox`es; an ENEMY or HAZARD one (a claw, an enemy's touch, spikes) is on `enemy_hitbox` and finds the `player_hurtbox`. A team never hurts itself. With `one_hit_per_target` each target is hit once until `reset_hits` (a new swing); without it (an enemy's touch), a target is hit again as soon as its invulnerability ends.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSHitbox`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `attack` | MDSAttackData |  | _(not documented)_ |
| `team` | Team | `Team.ENEMY` | _(not documented)_ |
| `one_hit_per_target` | bool | `true` | _(not documented)_ |
| `active` | bool | `true` | _(not documented)_ |
| `source` | Node |  | Who attacks (the knockback pushes away from it). Empty: the parent. |

**Signals** (Node dock > Signals, to connect): `hit_landed(target: Node, info: MDSDamageInfo)`

### 54. `MDSHurtbox`

**Is a:** `MDSHurtbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_hurtbox.gd`

Where something can be hit: an Area2D with a collision shape, on the `player_hurtbox` layer (team PLAYER) or the `enemy_hurtbox` layer (ENEMY, NEUTRAL: enemies, breakables, switches). `MDSHitbox`es of the other teams find it and give it their hit (`receive`): its `health` takes it, times `damage_multiplier` (a weak spot, an armoured back). A body with `mds_take_hit(info) -> int` (a breakable, a switch) takes the hit itself instead.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSHurtbox` to set its properties.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `health` | MDSHealth |  | The health hits go to. Empty: the body's `MDSHealth`. |
| `team` | Team | `Team.ENEMY` | _(not documented)_ |
| `damage_multiplier` | float | `1.0` | _(not documented)_ |
| `enabled` | bool | `true` | _(not documented)_ |
| **Hurt particles** | | | |
| `hurt_particles` | String | `""` | The particles that fly off it when hurt (`MDSHitParticles.PARTICLES`): empty, picked by the damage type (`MDSHitParticles.particles_for`); "none", none. An attack's own `MDSAttackData.hit_particles` wins. |
| `particle_color` | Color | `Color(0, 0, 0, 0)` | Their color (transparent: its team's, or the particles' own)... |
| `particle_fade` | Color | `Color(0, 0, 0, 0)` | ...and the color they fade to. |
| `particle_palette` |  | `PackedColorArray()` | Several colors instead: each particle one of them, picked at random (one: all of it). Wins over `particle_color`. |
| `particle_glow` | float (range) | `-1.0` | How strongly they glow: 0 not at all, 1 glowing, more brighter; less than 0, as they would (`MDSHitParticles.glow_for`). |
| `particle_size` | float (range) | `1.0` | How big each of them is: 1 as they are, 2 twice as big (times an attack's own `MDSAttackData.particle_size`). |

**Signals** (Node dock > Signals, to connect): `hurt(info: MDSDamageInfo)`

### 55. `MDSKnockback`

**Is a:** `MDSKnockback` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_knockback.gd`

Pushes its `body` back when it is hit, and stuns it for `hitstun_time`: the player's Hurt state and enemies wait for `is_stunned` to end. `resistance` (and the body's knockback resistance in its stats) takes some of the push away.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSKnockback` to set its properties.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `body` | CharacterBody2D |  | The body pushed. Empty: the parent. |
| `resistance` | float (range) | `0.0` | 0 to 1: how much of the push is taken away. |
| `hitstun_time` | float | `0.2` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `knocked(vector: Vector2)`

### 56. `MDSProjectile`

**Is a:** `MDSProjectile` → `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_projectile.gd`

A shot: spells and sub-weapons of the player (fired on `special`, costing mana), a turret's bolt. It flies at `velocity` (falling with `drop`), hits like an `MDSHitbox` of its team, and is gone after `lifetime` seconds, after `pierce` + 1 hits, or on touching terrain (unless `passes_walls`). Without a shape of its own it is a `radius` circle, drawn as a glowing ball.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSProjectile`.

**Inspector properties** (plus those of `MDSHitbox`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `velocity` |  | `Vector2(600, 0)` | _(not documented)_ |
| `drop` | float | `0.0` | Pull down on it (px/s²; an arrow, a lobbed bomb). |
| `lifetime` | float | `2.0` | _(not documented)_ |
| `pierce` | int | `0` | Targets it goes through before it is gone (0: the first one stops it). |
| `passes_walls` | bool | `false` | _(not documented)_ |
| `radius` | float | `10.0` | _(not documented)_ |
| `color` |  | `Color(0.65, 0.85, 1.0)` | _(not documented)_ |

### 57. `MDSReturningWeapon`

**Is a:** `MDSReturningWeapon` → `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_returning_weapon.gd`

A thrown weapon that comes back, like a chakram or a glaive. The player throws it with `throw` (B, gamepad right trigger) and the `throw` ability. It spins out at `speed` toward where the player aims (left, right, up, down or between; forward with nothing pressed), and comes back on reaching `throw_range` px or a wall, picking up speed and going through walls, until the player catches it. It hits each enemy once on the way out and once on the way back, going through them. One is out at a time; it is gone after `max_time` seconds if it can't get back. Its damage and knockback come from the attack controller's `throw_attack`, and it follows slowed time as the player does.

**Add it in Godot:** The attack controller (`MDSAttackController`) makes one for each throw. To use your own look, make a scene with an `MDSReturningWeapon` at its root and set it as the controller's `throw_weapon`.

**Use it in your game:** A weapon that hits enemies behind the player on its way back, or reaches switches across a gap.

**Inspector properties** (plus those of `MDSHitbox`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `speed` | float | `720.0` | Out speed, px/s. |
| `return_speed` | float | `900.0` | Speed it builds up to on the way back, px/s. |
| `throw_range` | float | `280.0` | How far it goes before it comes back, px. |
| `max_time` | float | `4.0` | Seconds it lives at most. |
| `catch_distance` | float | `26.0` | How near the player it is caught, px. |
| `radius` | float | `12.0` | Its circle, without a shape of its own. |
| `color` | Color | `Color(0.95, 0.82, 0.45)` | How it is drawn. |

**Signals** (Node dock > Signals, to connect): `caught()`, `turned(at_wall: bool)`

### 58. `MDSDamageNumber`

**Is a:** `MDSDamageNumber` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_damage_number.gd`

A hit's damage, floating up from the body it hurt and fading. `MDSHealth` shows one for each hit while the kit's `feel/damage_numbers` setting is on (off by default). It is put in the body's parent, so it stays where the hit was as the body moves on.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSDamageNumber`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `rise` | float | `36.0` | How far (px) it rises, and in how many seconds it is gone. |
| `lifetime` | float | `0.7` | _(not documented)_ |
| `offset` |  | `Vector2(0, -24)` | Where it starts, from the body's origin. |
| `jitter` | float | `6.0` | How far (px) to each side it may start, so numbers of quick hits don't overlap. |
| `color` |  | `Color(1.0, 0.92, 0.6)` | _(not documented)_ |
| `player_color` |  | `Color(1.0, 0.45, 0.4)` | The color of the player's own damage. |
| `font_size` | int | `18` | Before the options' text size. |

## 4. Enemies and bosses

Ready-made enemies, their data, and boss fights.

### 59. `MDSEnemy`

**Is a:** `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_enemy.gd`

An enemy: a CharacterBody2D in the `enemy` group (the scanner counts it, dark rooms light it, the camera director watches it) on the `enemy` layer, running on the same state machine as the player. Its parts are made when it starts if missing: an `MDSHealth` (from `data`'s stats), an `MDSHurtbox`, a contact `MDSHitbox` (touching it hurts), an `MDSKnockback`, an `MDSPlayerDetector` (sight with a line of sight through terrain) and an `MDSStateMachine` with the states of its kind (`_make_states`).

When it dies it drops its loot (currency and `MDSEnemyData.drops`, never persistent), counts for the bestiary and XP, and by `respawn`: NEVER is recorded (`MDSWorldGame.mark_defeated`: gone for good, like a boss), ON_REST comes back after the player rests on a bench, ON_ROOM_LOAD comes back whenever its room loads.

The templates are `MDSWalker`, `MDSFlyer`, `MDSTurret`, `MDSCharger` and `MDSAmbusher`; bosses are `MDSBoss`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSEnemy`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Base of every enemy. Usually you use a template (`gameplay/enemies/templates/*.tscn`) instead and set `data` (an `MDSEnemyData` for health, damage and drops) and `respawn` (NEVER, ON_REST, ON_ROOM_LOAD). For your own enemy, extend it and return your states from `_make_states()`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `data` | MDSEnemyData |  | Its `MDSEnemyData` (stats, drops, bestiary). |
| `animations` | MDSCharacterAnimations |  | Its art: an animation for each of its states and moves. Empty: the built-in drawing (`look`). |
| `respawn` | Respawn | `Respawn.ON_REST` | ON_ROOM_LOAD, ON_REST (after the player rests on a bench) or NEVER. |
| `facing` | int | `-1` | 1 facing right, -1 left. |
| `body_size` |  | `Vector2(40, 36)` | Its collision body (px). |
| `gravity` | float | `1400.0` | _(not documented)_ |
| `uses_gravity` | bool | `true` | _(not documented)_ |
| `max_fall_speed` | float | `900.0` | _(not documented)_ |
| `contact_damage` | int | `-1` | Damage of touching it (-1: its stats' contact_damage). |
| `dead_time` | float | `0.6` | Seconds it lingers after dying. |
| `look` | Look | `Look.CRAWLER` | Placeholder look drawn in code when it has no art. |
| `body_color` |  | `Color(0.72, 0.36, 0.3)` | _(not documented)_ |
| `resume_state` | StringName | `&""` | The state it goes back to after being hurt (empty: the first state). |
| `use_navigation` | bool | `true` | Steer along the room's navigation (`MDSRoomNavigation`) where it has one, to reach the player around walls; off, or with none, it heads straight for them. |
| **Hits and hurts** | | | |
| `damage_type` | String | `""` | The damage type of its attacks (touching it, its shots): "fire" burns, "ice" freezes, "shock" electrocutes... (see `MDSAttackFX` and `MDSHitParticles`). Empty: its attacks' own. |
| `attack_color` | Color | `Color(0, 0, 0, 0)` | The color of its attacks' effects (transparent: an enemy's, from the Project Settings)... |
| `attack_glow` | Color | `Color(0, 0, 0, 0)` | ...and the light round them. |
| `fight_fx` | MDSFightFX |  | The shader effects of its moves: what a swing, a slam, a shot, a zone, a vanish... play, in which colors (see `MDSFightFX`). A combat style sets one. Empty: only its hits' own. |
| `hurt_particles` | String | `""` | The particles flying off it when hurt (`MDSHitParticles.PARTICLES`; empty: its hurtbox's, else picked by the damage type). |
| `particle_palette` |  | `PackedColorArray()` | Their colors: each particle one of them (one: all of it; empty: as they would be). |
| `particle_glow` | float (range) | `-1.0` | How strongly they glow: 0 not at all, 1 glowing, more brighter; less than 0, as they would. |
| `particle_size` | float (range) | `0.0` | How big each of them is: 1 as they are, 2 twice as big (0: its hurtbox's). |
| `follows_planes` | float (range) | `0.0` | In a room with planes (`MDSPlane`): seconds after the player steps to another plane that it comes there too, where nothing solid is in its way (0: it doesn't). Under an MDSPlane it stands still with its plane until then. Under none it has a plane of its own and never stops: what it does goes past a player who has stepped out of its plane, until it comes too. |

**Signals** (Node dock > Signals, to connect): `died`, `hurt(info: MDSDamageInfo)`, `move_started(move: MDSMove, animation: StringName, seconds: float, hit_seconds: float)` (a move of its fight started: the animation it asks for, `MDSMove.animation` or its kind's, how long it lasts and when its blow lands, in real seconds; MDS 2.5D plays it on the enemy's 3D model), `move_ended(move: MDSMove)`

### 60. `MDSEnemyData`

**Is a:** `MDSEnemyData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_enemy_data.gd`

An enemy's definition (`MDSEnemy`): its stats, what it drops, its currency and XP, and its bestiary entry (the pause menu's Bestiary lists the enemies defeated).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSEnemyData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSEnemyData**).

**Use it in your game:** An enemy kind: id, name, `stats` (health, contact damage), currency it drops, a `drops` table, XP and bestiary text. Share one `.tres` between all enemies of that kind.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | _(not documented)_ |
| `display_name` | String | `""` | _(not documented)_ |
| `stats` | MDSCombatStats |  | Health, contact damage, defense (`MDSCombatStats`). |
| `drops` | MDSDropTable |  | Its `MDSDropTable`. |
| `currency_drop` |  | `Vector2i(2, 5)` | Currency dropped: between x and y. |
| `xp` | int | `0` | Experience given, with the LEVELS progression. |
| `bestiary_text` | String (multiline) | `""` | _(not documented)_ |
| `hurt_sound` | MDSSoundEvent |  | Its sound when hurt (empty: the bank's `enemy_hurt`; see `MDSSfx`). |
| `death_sound` | MDSSoundEvent |  | Its sound when it dies (empty: the bank's `enemy_death`). |
| `state_sounds` | Dictionary[StringName, MDSSoundEvent] | `{}` | A sound for each of its states (`Windup`, `Attack`, `Swoop`...), as it goes into it, and for each of its fight moves, by the name of the `MDSMove.animation` it plays. A looping stream follows it and lasts as long as the state or the move does. |
| `step_sound` | MDSSoundEvent |  | Its steps, on the ground: one every `step_stride` px. |
| `step_stride` | float (range) | `64.0` | How far it walks from one step to the next, px. |
| `call_sound` | MDSSoundEvent |  | What it says to itself while nothing happens to it... |
| `call_every` | Vector2 | `Vector2(4.0, 9.0)` | ...after between x and y seconds, again and again. |

### 61. `MDSDropTable`

**Is a:** `MDSDropTable` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_drop_table.gd`

Loot: each entry {item: MDSItemData (or an item id), chance: 0 to 1, min, max} is rolled on its own when an enemy dies (`roll`).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSDropTable` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSDropTable**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `entries` | Array[Dictionary] | `[]` | _(not documented)_ |

### 62. `MDSWalker`

**Is a:** `MDSWalker` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_walker.gd`

An enemy that walks: Patrol (to and fro, turning at walls and ledges), Turn, Chase (toward the player it sees, stopping at ledges), Attack (a lunge when close), Hurt, Dead. Where the room has navigation (`MDSRoomNavigation`), Chase follows its path: it turns the way the path goes and steps off a ledge when the path leads down to the player.

**Add it in Godot:** Drag `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_walker.tscn` from the FileSystem dock into a room scene (or Instantiate Child Scene).

**Use it in your game:** Patrols, chases when it sees the player, lunges. Drag `templates/mds_walker.tscn` onto a floor in a room.

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `patrol_speed` | float | `70.0` | _(not documented)_ |
| `chase_speed` | float | `150.0` | _(not documented)_ |
| `attack_range` | float | `70.0` | _(not documented)_ |
| `lunge_speed` | float | `300.0` | _(not documented)_ |
| `windup_time` | float | `0.3` | _(not documented)_ |

### 63. `MDSFlyer`

**Is a:** `MDSFlyer` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_flyer.gd`

An enemy that flies: Hover (bobbing about where it started), Swoop (a dive at where the player was), Return (back home), Hurt, Dead. No gravity. Swoop and Return go around walls along the room's navigation (`MDSRoomNavigation`) where it has one.

**Add it in Godot:** Drag `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_flyer.tscn` from the FileSystem dock into a room scene (or Instantiate Child Scene).

**Use it in your game:** Hovers where it starts and swoops at the player. Place it in the air (`templates/mds_flyer.tscn`).

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `hover_radius` | float | `40.0` | _(not documented)_ |
| `hover_speed` | float | `60.0` | _(not documented)_ |
| `swoop_speed` | float | `320.0` | _(not documented)_ |
| `swoop_time` | float | `1.1` | _(not documented)_ |
| `swoop_cooldown` | float | `1.4` | _(not documented)_ |

### 64. `MDSCharger`

**Is a:** `MDSCharger` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_charger.gd`

An enemy that charges: Idle (until it sees the player), Windup (it shakes, telegraphing, for `windup_time`), Charge (straight ahead at `charge_speed`), Stunned (it hit a wall: dazed and open to hits for `stun_time`), Hurt, Dead. With `rest_time` it also stands and gets its breath after a charge that hit nothing: jump over it, then strike.

**Add it in Godot:** Drag `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_charger.tscn` from the FileSystem dock into a room scene (or Instantiate Child Scene).

**Use it in your game:** Waits, telegraphs, then charges; stunned when it hits a wall (a chance to strike back).

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `windup_time` | float | `0.6` | _(not documented)_ |
| `charge_speed` | float | `440.0` | _(not documented)_ |
| `max_charge_time` | float | `1.8` | _(not documented)_ |
| `stun_time` | float | `1.4` | _(not documented)_ |
| `rest_time` | float | `0.0` | Seconds it stands after a charge that hit no wall before it can charge again. |

### 65. `MDSTurret`

**Is a:** `MDSTurret` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_turret.gd`

An enemy fixed in place that shoots: Idle (until it sees the player), Aim (turning toward it for `aim_time`), Fire (an `MDSProjectile` at it, then `fire_interval` before the next), Hurt, Dead. No gravity, no knockback.

**Add it in Godot:** Drag `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_turret.tscn` from the FileSystem dock into a room scene (or Instantiate Child Scene).

**Use it in your game:** Fixed in place, aims and fires projectiles at the player in sight. Mount it on a wall or ledge with a clear line of sight.

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `projectile` | PackedScene |  | The shot (`MDSProjectile` scene). Empty: a plain bolt. |
| `projectile_speed` | float | `380.0` | _(not documented)_ |
| `projectile_damage` | int | `1` | _(not documented)_ |
| `aim_time` | float | `0.45` | _(not documented)_ |
| `fire_interval` | float | `1.6` | _(not documented)_ |

### 66. `MDSAmbusher`

**Is a:** `MDSAmbusher` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_ambusher.gd`

An enemy that lies in wait: Hidden (in the ground, harmless and unhittable), Reveal (it bursts out when the player comes within `reveal_range`), Attack (a lunge at the player), Retreat (back into the ground when the player is far), Dead.

**Add it in Godot:** Drag `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_ambusher.tscn` from the FileSystem dock into a room scene (or Instantiate Child Scene).

**Use it in your game:** Hidden until the player comes close, then bursts out.

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `reveal_range` | float | `150.0` | _(not documented)_ |
| `lunge_speed` | float | `320.0` | _(not documented)_ |
| `hide_after` | float | `2.5` | _(not documented)_ |
| `hidden_alpha` | float (range) | `0.15` | How much of it shows while it lies in wait: 0.15 all but gone (in the ground), 1 in plain sight, a statue among statues. Below 0.5 its 3D model (MDS 2.5D) isn't shown. |
| `reveal_time` | float (range) | `0.35` | Seconds between the player coming near and its lunge: the warning. |
| `lunge_lift` | float (range) | `260.0` | How hard it leaps up as it lunges (px/s). |

### 67. `MDSPlayerDetector`

**Is a:** `MDSPlayerDetector` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_player_detector.gd`

An enemy's eyes: a circle of `sight_range` around it, and a line of sight through terrain (layer 1). `sees_player` is true while the player is in it and nothing solid is between them (with `needs_line_of_sight`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPlayerDetector`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `sight_range` | float | `360.0` | _(not documented)_ |
| `needs_line_of_sight` | bool | `true` | _(not documented)_ |
| `view_half_angle` | float (range) | `180.0` | Only in front of the enemy (its facing), with this half angle in degrees (180: all round). |

**Signals** (Node dock > Signals, to connect): `player_seen(player: Node2D)`, `player_lost`

### 68. `MDSSpawner`

**Is a:** `MDSSpawner` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_spawner.gd`

Spawns waves of enemies (an arena's adds, a gauntlet): wave i brings `waves enemies, taken in turn from `enemies` (scenes of `MDSEnemy`; empty: walkers), no more than `max_alive` at once, within `spread` px of it. The next wave starts when one is cleared. Spawned enemies come back whenever the room loads (ON_ROOM_LOAD): nothing is saved. It starts on its own (`autostart`), when `arena`'s fight starts, or by `start`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSpawner`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Waves of enemies (an arena's adds, a gauntlet): set the scenes and how many per wave.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `enemies` | Array[PackedScene] | `[]` | _(not documented)_ |
| `waves` | PackedInt32Array | `[3]` | _(not documented)_ |
| `max_alive` | int | `3` | _(not documented)_ |
| `spread` | float | `200.0` | _(not documented)_ |
| `interval` | float | `0.6` | Seconds between two spawns. |
| `autostart` | bool | `false` | _(not documented)_ |
| `arena` | MDSBossArena |  | Starts with this arena's fight. |
| `start_range` | float (range) | `0.0` | Starts when the player comes this near (px; 0: not by itself). |
| `endless` | bool | `false` | After the last wave the last one comes again, and again. |
| `source` | Node |  | What they come out of: once it is gone (a nest that was broken) no more come. |

**Signals** (Node dock > Signals, to connect): `wave_started(index: int)`, `wave_cleared(index: int)`, `finished`

### 69. `MDSRoomNavigation`

**Is a:** `MDSRoomNavigation` → `NavigationRegion2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_room_navigation.gd`

A room's navigation, built from its collision when the game runs: the same solids the room check copies (tile layers, solid freeform shapes, static bodies) are the walls, and the open space between them, kept `agent_radius` away from the walls, is where enemies may go. Flyers and walkers steer along it (`MDSEnemy.steer_toward`) to reach the player around walls; a walker also steps off a ledge when the player is below. Without it they head straight for the player, as before. `MDSWorldGame` gives every room with enemies or spawners one when the room loads (`room_navigation`), so most rooms need nothing.

**Add it in Godot:** Only to change its numbers: in a room scene, Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRoomNavigation`, as a child of the room's root.

**Use it in your game:** Nothing to do: enemies use it on their own. Turn it off for one enemy with its `use_navigation`, or for the whole game with `MDSWorldGame.room_navigation`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `agent_radius` | float (range) | `20.0` | How far from walls a path keeps, in pixels (about half an enemy's size). |
| `bounds` | Rect2 | `Rect2(0, 0, 0, 0)` | The open space to navigate, in the room's coordinates. Empty: the box around the room's solids, grown by `margin`. |
| `margin` | float | `32.0` | How far past its solids an automatic `bounds` reaches, in pixels. |

**Signals** (Node dock > Signals, to connect): `built`

### 70. `MDSBoss`

**Is a:** `MDSBoss` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_boss.gd`

A boss: an `MDSEnemy` in the `boss` group, recorded by `boss_name` when defeated (`respawn` is always NEVER, and `mds_boss_name` metadata names it, so the scanner, `MDSWorldGame.is_boss_defeated` and `boss:<name>` objectives know it). Defeated, it is gone when its room loads again.

It waits (Dormant) until its `MDSBossArena` starts the fight (`start_fight`), then rests a moment between attacks, each picked from its current phase's `MDSBossPhase.attack_states`: Swipe (walks up and strikes), Charge (rushes across), Slam (leaps at the player and crashes down with a shockwave), Volley (a fan of shots). At each phase's `MDSBossPhase.health_threshold` it staggers (Stagger, its enter animation, a camera punch-in) and fights on with that phase's attacks at its speed. Without phases it has two: Swipe and Charge, then from half its health Slam, Volley and Charge, faster.

With an `MDSDialogueBox` in the game it speaks: `intro_dialogue` as the fight starts and `defeat_dialogue` as it falls, named `boss_name` (the game waits meanwhile).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSBoss`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A boss enemy: set `boss_name` (it must match the room's `boss` on the map so `boss:<name>` requirements and objectives work), its `data` (health), and optionally `phases` (`MDSBossPhase`: at what health, which attacks, how fast). Defeated, it's gone for good.

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `boss_name` | String | `""` | Its name; must match the room's `boss` on the map (`boss:<name>`). |
| `phases` | Array[MDSBossPhase] | `[]` | Its `MDSBossPhase`s. Empty: two phases (Swipe and Charge; from half health Slam, Volley and Charge, faster). |
| `arena` | Node |  | Its arena (which starts the fight). Empty: the fight starts when the player comes near. |
| `intro_dialogue` | MDSDialogueData |  | Said when the fight starts (with an `MDSDialogueBox` in the game). |
| `defeat_dialogue` | MDSDialogueData |  | Said when it falls, before it fades away. |
| `music` | AudioStream |  | Its fight's music. Empty: the area's boss_music. |
| `walk_speed` | float | `110.0` | _(not documented)_ |
| `charge_speed` | float | `520.0` | _(not documented)_ |
| `leap_speed` | float | `640.0` | _(not documented)_ |
| `volley_count` | int | `5` | _(not documented)_ |
| `shot_speed` | float | `360.0` | _(not documented)_ |
| `attack_damage` | int | `2` | Damage of its strikes. |
| `rest_time` | float | `0.9` | Seconds of rest between attacks (shorter in faster phases). |
| `wake_range` | float | `0.0` | Starts the fight on its own when the player comes this close, with no arena (0: never). |
| `stagger_hits` | int | `0` | After this many hits it is staggered: it stops and takes hits freely (0: never). |
| `stagger_time` | float | `2.0` | How long a stagger from hits lasts. |
| `phase_pause` | float | `0.8` | How long it reels at a phase change. |
| `open_when` | PackedStringArray | `[]` | It can only be hurt while all of these are met (`flag:<name>`...): something else in the room opens its guard, such as an `MDSSwitch` that is struck. As they become met it reels, open, for as long as they are (`opened`, `closed`). Empty: it can always be hurt. |
| `phase_flag` | String | `""` | The story flag that says which phase it is in (0, 1, 2...), for conditions elsewhere: a different switch for each phase. Empty: none. |
| `phase_clears` | PackedStringArray | `[]` | Story flags that go off as it changes phase: the one that opened its guard (`open_when`), so that each phase asks for an opening of its own. |

**Signals** (Node dock > Signals, to connect): `fight_started`, `phase_changed(index: int)`, `staggered`

### 71. `MDSBossPhase`

**Is a:** `MDSBossPhase` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_boss_phase.gd`

A phase of a boss (`MDSBoss`): it starts when the boss's health falls to `health_threshold` of its maximum (1: from the start), plays `enter_animation`, and attacks with `attack_states` (state names of the boss's state machine) at `speed_multiplier`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSBossPhase` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSBossPhase**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `health_threshold` | float (range) | `1.0` | Share of health at which the phase starts (1.0: from the start). |
| `attack_states` | PackedStringArray | `[]` | Attacks picked from in this phase (Swipe, Charge, Slam, Volley). |
| `speed_multiplier` | float | `1.0` | How much faster it is in this phase. |
| `enter_animation` | StringName | `&""` | _(not documented)_ |

### 72. `MDSBossArena`

**Is a:** `MDSBossArena` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_boss_arena.gd`

Where a boss fight happens: when the player walks into it (`size`, centred on the node), its `doors` close, the boss music starts (`MDSMusic.play_boss`: `music`, else the boss's, else the area's `boss_music`), the camera director frames the boss (`MDSCameraDirector.frame_threat`, or shows `frame_area`), the HUD shows the boss's health (`MDSGameplay.boss_started`) and the boss starts (`MDSBoss.start_fight`).

When the boss falls it is recorded by name (`MDSWorldGame.mark_defeated`), the music goes back to the area's (`MDSMusic.end_boss`), the director lets go, the doors open, `grants` (an ability) is granted, and `MDSGameplay.boss_ended` reports the win. If the player dies the arena resets when the room loads again, the boss at its first phase. A boss already defeated leaves the arena idle and its doors open.

Doors that should stay shut until the boss is beaten are `MDSGateBarrier`s with `requires = ["boss:<name>"]`.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSBossArena`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** An Area2D covering the fight: when the player walks in, `doors` close, boss music plays, the camera frames the boss, the HUD shows its health bar, and the boss starts. Assign `boss` and `doors`. Put an `MDSGateBarrier` with `requires = ["boss:<name>"]` on the way out.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `boss` | MDSBoss |  | The boss this arena starts. |
| `doors` | Array[MDSArenaDoor] | `[]` | `MDSArenaDoor`s that close during the fight. |
| `frame_area` |  | `Rect2()` | What the camera shows when the fight starts (world px). Empty: the boss (and the player). |
| `size` |  | `Vector2(900, 480)` | The area that starts the fight when the player enters (px, centred). |
| `grants` | String | `""` | An ability granted for winning (empty: none). |
| `music` | AudioStream |  | Music for this fight (else the boss's, else the area's boss music). |

**Signals** (Node dock > Signals, to connect): `fight_started(boss: MDSBoss)`, `fight_won(boss: MDSBoss)`

### 72a. `MDSWaveArena`

**Is a:** `MDSWaveArena` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_wave_arena.gd`

A fight with enemies that come in waves: when the player walks into it its `doors` close and the first wave is there; when all of a wave have fallen the next one comes, and after the last the doors open and the story flag `flag` is set, for good. If the player dies it starts over as the room loads again.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSWaveArena`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Under it a `Node2D` for each wave (`Wave1`, `Wave2`...), in order, with that wave's enemies where they are to stand; until their wave comes they aren't there. An `MDSPuzzle` with `solved_when = ["flag:<flag>"]` saves the game as it is won.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(900, 480)` | The area that starts the fight when the player enters (px, centred). |
| `doors` | Array[MDSArenaDoor] | `[]` | `MDSArenaDoor`s that close during the fight. |
| `flag` | String | `""` | The story flag set once it is won, and kept in the save. |
| `starts_when` | PackedStringArray | `[]` | Conditions for it to start at all. |
| `pause` | float (range) | `1.2` | Seconds between a wave's last enemy falling and the next wave. |
| `overlap` | int (range) | `0` | The next wave comes already when this many of the last one still stand. |
| `grace` | float (range) | `0.5` | Seconds an enemy that comes stands dazed first. |
| `music` | AudioStream | `` | Played while it goes on, in place of the area's music. |
| `frame_area` | Rect2 | `Rect2()` | What the camera shows while it goes on (px in the world; empty: it follows the player). |

**Signals** (Node dock > Signals, to connect): `fight_started()`, `wave_started(index: int)`, `fight_won()`

### 73. `MDSArenaDoor`

**Is a:** `MDSArenaDoor` → `StaticBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_arena_door.gd`

A door of a boss arena (`MDSBossArena`): open (no collision, its bars up) until the fight starts, shut during it, open again after. `size` is centred on the node.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSArenaDoor`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A door that shuts while a boss fight runs (assign it to the arena's `doors`). Its `size` should close the doorway.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(40, 180)` | _(not documented)_ |
| `color` |  | `Color(0.35, 0.3, 0.32)` | _(not documented)_ |
| `close_time` | float | `0.35` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `shut`, `opened`

### 74. `MDSEnemyState`

**Is a:** `MDSEnemyState` → `MDSState` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/enemies/mds_enemy_state.gd`

A state of an `MDSEnemy`'s state machine (patrol, chase, swoop, fire...). `enemy` is the enemy; its helpers (`MDSEnemy.walk`, `MDSEnemy.fall`, `MDSEnemy.sees_player`) are the shared moves. The templates (`MDSWalker`, `MDSFlyer`, `MDSTurret`, `MDSCharger`, `MDSAmbusher`) and `MDSBoss` define theirs; a game adds its own by extending this.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSEnemyState`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Inspector properties**:

_No Inspector properties of its own._

## 5. Fights made of moves

Bosses and enemies whose fights are built from moves: resources you set in the inspector, in code or as a graph in the **Fight editor** (first drop-down of the MetDevSys panel). Start from a combat style, a recipe or the 151 moves of the library; see `docs/combat_styles.md`.

### 75. `MDSMoveBoss`

**Is a:** `MDSMoveBoss` → `MDSBoss` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_boss.gd`

A boss that fights with moves (`MDSMove`) instead of `MDSBoss`'s built-in attacks. Its `MDSBoss.phases` are `MDSMovePhase`s, set in the inspector. Or name a `recipe`, a whole fight from `MDSMoveRecipes`. Or inherit it and override `_make_phases`:

```gdscript
class_name Hopper
extends MDSMoveBoss

func _make_phases() -> Array[MDSBossPhase]:
    var hop := MDSMoveLeap.of(MDSMove.Anchor.PLAYER, 300.0)
    return [MDSMovePhase.of(1.0, MDSMoveSequence.of([hop, MDSMoveWait.of(0.5)]))]
```

A stagger or a phase change stops what it was doing and clears what it left in the room, except a partner (`add_partner`). The fight goes on until its partners have fallen too.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMoveBoss`.

**Use it in your game:** Put it in the room with an `MDSBossArena`, set `boss_name` and `data`, then give it a fight: a `style` (one of the 20 combat styles), a `recipe`, or your own `phases` of `MDSMovePhase`. Select it and open the **Fight editor** (first drop-down of the MetDevSys panel) to see the fight as a graph and edit it. `move_cue` tells your scene of an `MDSMoveCue`'s `cue`.

**Inspector properties** (plus those of `MDSBoss`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `recipe` | String | `""` | A fight from `MDSMoveRecipes`, used when `MDSBoss.phases` is empty. |
| `style` | String | `""` | A fight from `MDSCombatStyles` (its boss version), used when `MDSBoss.phases` and `recipe` are empty. |
| `falls_when_staggered` | bool | `false` | It drops to the ground when staggered, and flies again after. |
| `on_death` | MDSMoveSummon |  | Runs the moment it dies (a `MDSMoveSummon` partner it hadn't called yet). |

**Signals** (Node dock > Signals, to connect): `move_cue(cue: StringName)`

### 76. `MDSMoveEnemy`

**Is a:** `MDSMoveEnemy` → `MDSEnemy` → `CharacterBody2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_enemy.gd`

An ordinary enemy that fights with moves (`MDSMove`): it waits until it sees the player, then runs `moves`. Inherit it and override `_make_moves` to build them in code.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMoveEnemy`.

**Use it in your game:** An enemy whose attack is more than a lunge: set `moves` to a single move or a tree of them, or pick a light `style`. With `wait_to_see` on it stands until it sees the player. Edit it in the **Fight editor**, like a boss.

**Inspector properties** (plus those of `MDSEnemy`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `moves` | MDSMove |  | What it does in a fight, usually an `MDSMovePick` of its attacks. |
| `wait_to_see` | bool | `true` | It waits to see the player. Off: it starts at once. |
| `style` | String | `""` | A way to fight from `MDSCombatStyles` (its light version: its look and moves), used when `moves` is empty. |

**Signals** (Node dock > Signals, to connect): `move_cue(cue: StringName)`

### 77. `MDSMovePhase`

**Is a:** `MDSMovePhase` → `MDSBossPhase` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_phase.gd`

A phase of an `MDSMoveBoss`: `moves` runs over and over from when its health falls to `MDSBossPhase.health_threshold`, at `MDSBossPhase.speed_multiplier`.

**Add it in Godot:** In an `MDSMoveBoss`'s `phases`: **Add Element** > **New MDSMovePhase**, or a new phase tab in the **Fight editor**.

**Use it in your game:** One stage of the fight: set `health_threshold` (1.0 for the first phase, 0.5 for one from half health) and `moves`, usually an `MDSMovePick` of its attacks. `opening` plays once as the phase starts; `reactions` can break into what it is doing.

**Inspector properties** (plus those of `MDSBossPhase`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `moves` | MDSMove |  | What it does in this phase, usually an `MDSMovePick` of its attacks. |
| `opening` | MDSMove |  | Played once as the phase starts: a laugh, a scream, its new attack straight away. |
| `reactions` | Array[MDSMove] | `[]` | Moves that cut in as soon as their `MDSMove.when` holds, whatever it is doing (unless that isn't `MDSMove.interruptible`): backing off a player too close, answering a hit. |

### 78. `MDSMove`

**Is a:** `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move.gd`

One thing an enemy does in a fight: a lunge, a volley, a wait. Moves are resources, so they are set in the inspector and shared between enemies: what one enemy is doing with a move is kept in its `MDSMoveContext` (`mem`), never here. `MDSMoveSequence`, `MDSMovePick`, `MDSMoveRepeat` and `MDSMoveParallel` hold other moves, so a whole fight is one tree of them, run by an `MDSMoveBoss`, an `MDSMoveEnemy` or any enemy with an `MDSMoveState`.

To add your own, extend this and override `_start`, `_update` and `_stop`.

**Add it in Godot:** Not used by itself: use one of the moves below, or extend it.

**Use it in your game:** The settings every move has. `when` says when it may start, `cancel_when` what cuts it short, `weight` and `cooldown` how often an `MDSMovePick` takes it, `look` what it is made of, `damage` how hard it hits. Switch `enabled` off to try a fight without it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `title` | String | `""` | A name for the editor and the debug log. |
| `enabled` | bool | `true` | Off: the fight skips it, and everything it holds, as if it weren't there (to try a fight without it). A pick never picks it, a sequence goes on to the next move, and run on its own it ends at once. |
| `when` | Array[MDSMoveCondition] | `[]` | It can only be picked while all of these hold. |
| `cancel_when` | Array[MDSMoveCondition] | `[]` | It stops at once when any of these holds (a third swing cut short). |
| `weight` | float (range) | `1.0` | How likely `MDSMovePick` is to pick it, against the others. |
| `cooldown` | float (range) | `0.0` | Seconds before it can be picked again. |
| `animation` | StringName | `&""` | Played when it starts: one of the enemy's `MDSEnemy.animations`, or of its AnimationPlayer. Empty: the animation of its kind (`animation_key`), if the enemy has animations. |
| `interruptible` | bool | `true` | Off: a reaction (`MDSMovePhase.reactions`) waits for it to end. |
| `look` | MDSMoveLook |  | How it looks: what its zones and shots are made of, its effects and colors. Empty: the look of the move that holds it, else the fighter's `MDSEnemy.fight_fx`. A container's look is the look of every move in it that has none of its own. |
| **Its hit** | | | |
| `damage` | int | `1` | Damage of its hit, without an `attack` (0: harmless). |
| `attack` | MDSAttackData |  | Its hit in full, with its effects. Empty: a plain one of `damage`. |

### 79. `MDSMoveSequence`

**Is a:** `MDSMoveSequence` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_sequence.gd`

Its moves one after another: a triple cut, a leap into a lunge. A move that can't start or fails ends it, unless `keep_going`. A move switched off (`MDSMove.enabled`) is skipped.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveSequence**.

**Use it in your game:** A combo: a leap, a strike, then an `MDSMoveWait` as the player's opening. Turn `keep_going` on when a move that can't start shouldn't end the rest.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `moves` | Array[MDSMove] | `[]` | _(not documented)_ |
| `keep_going` | bool | `false` | A move that fails or can't start is skipped. |

### 80. `MDSMovePick`

**Is a:** `MDSMovePick` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_pick.gd`

One of its moves: at random by `MDSMove.weight`, the first that can start, or each in turn. Fails when none can start. What it picks can be held back by its `MDSMove.when` and `MDSMove.cooldown`, so a phase's attacks are a pick of them.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMovePick**.

**Use it in your game:** The usual top of a phase: put its attacks in `moves` and let it choose. `no_repeat` stops the same one twice in a row; give strong attacks a `cooldown` or a small `weight`.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `moves` | Array[MDSMove] | `[]` | _(not documented)_ |
| `mode` | Mode | `Mode.RANDOM` | _(not documented)_ |
| `no_repeat` | bool | `true` | RANDOM: not the same one twice in a row, when there is another. |

### 81. `MDSMoveParallel`

**Is a:** `MDSMoveParallel` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_parallel.gd`

Its moves all at once: a flight while it fires, a dash that leaves a trail. Done when all are, or as soon as the first is (`until_first`).

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveParallel**.

**Use it in your game:** Two things at once: an `MDSMoveFly` with an `MDSMoveShoot`. With `until_first` it ends with the first to finish, so a short move can time a long one.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `moves` | Array[MDSMove] | `[]` | _(not documented)_ |
| `until_first` | bool | `false` | _(not documented)_ |

### 82. `MDSMoveRepeat`

**Is a:** `MDSMoveRepeat` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_repeat.gd`

Its move again and again: `times`, or until its `MDSMove.cancel_when` holds.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveRepeat**.

**Use it in your game:** The same move `times` times: three dashes in a row. Set the repeated move's `cancel_when`, or its own, to stop early.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `move` | MDSMove |  | _(not documented)_ |
| `times` | int | `2` | 0: forever (stop it with `MDSMove.cancel_when`). |

### 83. `MDSMoveWait`

**Is a:** `MDSMoveWait` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_wait.gd`

It stands still for a moment: the rest between attacks, the opening after one.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveWait**.

**Use it in your game:** The breath between attacks. `extra` adds a random bit so the rhythm can't be learnt by heart. Longer waits make an easier boss.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `seconds` | float (range) | `0.6` | _(not documented)_ |
| `extra` | float (range) | `0.0` | Up to this much longer, at random. |
| `face_player` | bool | `true` | It keeps facing the player. |

### 84. `MDSMoveCue`

**Is a:** `MDSMoveCue` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_cue.gd`

A beat of the fight with no hit in it: a screech that shakes the screen, a line of dialogue, a flag for later moves (`MDSMoveCondition.Kind.FLAG`), a signal for your own scene. It holds for `seconds`.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveCue**.

**Use it in your game:** Drama with no hit: `shake_pixels` and `sound` for a roar, `dialogue` for a taunt, `set_flag` for later moves to ask about, `cue` for a signal your scene answers (a door falling).

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `seconds` | float (range) | `0.0` | _(not documented)_ |
| `shake_pixels` | float | `0.0` | Camera shake (pixels). |
| `play_fx` | bool | `true` | It plays its fighter's roar effect as it starts (`MDSFightFX.roar`). |
| `shake_seconds` | float (range) | `0.3` | _(not documented)_ |
| `punch` | float (range) | `1.0` | Camera push-in (1: none). |
| `hitstop_ms` | int | `0` | The game freezes for this long (ms). |
| `set_flag` | StringName | `&""` | Set on the fight's flags... |
| `flag_value` | bool | `true` | ...to this. |
| `cue` | StringName | `&""` | Emitted by the enemy as `MDSEnemy.cue`, if it has one by this name. |
| `dialogue` | MDSDialogueData |  | Said by it. |
| `sound` | AudioStream |  | Heard when it starts. |

### 85. `MDSMoveStrike`

**Is a:** `MDSMoveStrike` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_strike.gd`

One swing: it winds up, its hit is on for a moment, then it recovers, which is the player's opening. Chain them in an `MDSMoveSequence` for a double or triple cut, with a move between to follow the player.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveStrike**.

**Use it in your game:** A sword cut or a claw. `windup` is the warning, `recovery` the opening; `size` and `offset` place the hit in front of it, and `step` moves it forward as it swings.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `windup` | float (range) | `0.3` | _(not documented)_ |
| `active` | float (range) | `0.15` | _(not documented)_ |
| `recovery` | float (range) | `0.3` | _(not documented)_ |
| `size` | Vector2 | `Vector2(110, 70)` | Its hit, in front of it... |
| `offset` | Vector2 | `Vector2(70, 0)` | ...this far from its middle, facing right. Y below 0 is up. |
| `reach_floor` | bool | `false` | Its hit reaches down to the floor, however far that is (a swipe from the ceiling). |
| `step` | float (range) | `0.0` | It steps forward as it swings, at this speed. |
| `face_player` | bool | `true` | It turns to the player as it winds up. |
| `windup_tint` | Color | `Color(1.0, 0.55, 0.45, 1.0)` | How it looks while it winds up: the warning (transparent: as it is). |

### 86. `MDSMoveDash`

**Is a:** `MDSMoveDash` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_dash.gd`

It rushes in a line: a lunge, a swoop that skids along the ground, a retreat, a whirlwind that bounces off the walls. It hits on the way when it has `hit_size`.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveDash**.

**Use it in your game:** A lunge at the player (`aim`), or away from it. Set `hit_size` for it to hurt on the way, `bounces` for a whirl off the walls, `wall_shake` for a charge that slams into one.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `aim` | Aim | `Aim.TOWARD_PLAYER` | _(not documented)_ |
| `angle` | float (range) | `45.0` | ANGLE: degrees, 0 forward, 90 straight down. |
| `speed` | float (range) | `700.0` | _(not documented)_ |
| `seconds` | float (range) | `0.5` | Seconds of the rush. |
| `windup` | float (range) | `0.3` | Seconds it holds still first, aimed: the warning. |
| `keep_gravity` | bool | `true` | It still falls during the rush (a dash along the ground). Off: it flies straight. |
| `skid` | float (range) | `0.0` | A rush reaching the floor skids along it for this long. |
| `bounces` | int | `0` | How many times it comes back off a wall. |
| `stop_at_wall` | bool | `true` | It stops at a wall. Off: it presses on until its time is up. |
| `hit_size` | Vector2 | `Vector2.ZERO` | Its hit, this big (none: it only moves). |
| `wall_shake` | float | `0.0` | Camera shake when it stops at a wall (pixels). |

### 87. `MDSMoveLeap`

**Is a:** `MDSMoveLeap` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_leap.gd`

It jumps in an arc: at the player, straight up, to the far side. It ends at the top of the jump, ready for an attack in the air, or on landing, where it can slam.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveLeap**.

**Use it in your game:** A jump onto the player: set `slam_size` for a landing that hurts. Set `end_at` to the top of the jump to follow with an attack in the air.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `target` | MDSMove.Anchor | `MDSMove.Anchor.PLAYER` | _(not documented)_ |
| `offset` | Vector2 | `Vector2.ZERO` | _(not documented)_ |
| `height` | float (range) | `260.0` | How high it goes, in pixels above where it left the ground. |
| `end_at` | EndAt | `EndAt.LANDING` | _(not documented)_ |
| `windup` | float (range) | `0.2` | Seconds it crouches first: the warning. |
| `leap_gravity` | float | `0.0` | Pulling it down during the leap. 0: its own gravity. |
| `slam_size` | Vector2 | `Vector2.ZERO` | Landing, a hit of this size at its feet (none: no slam). |
| `slam_time` | float (range) | `0.15` | _(not documented)_ |
| `slam_shake` | float | `0.0` | _(not documented)_ |

### 88. `MDSMoveFly`

**Is a:** `MDSMoveFly` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_fly.gd`

It flies to a place: over the player, up to the ceiling, back to the middle of its area. Gravity doesn't hold it while it does. It ends on arriving, or when its time is up.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveFly**.

**Use it in your game:** Takes the fighter to a spot (`target`) before an attack from above. With `follow` it keeps after a target that moves; `max_seconds` ends it if it can't get there.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `target` | MDSMove.Anchor | `MDSMove.Anchor.ABOVE_PLAYER` | _(not documented)_ |
| `offset` | Vector2 | `Vector2.ZERO` | _(not documented)_ |
| `speed` | float (range) | `500.0` | _(not documented)_ |
| `arrive_within` | float (range) | `12.0` | Close enough, in pixels. |
| `max_seconds` | float (range) | `2.0` | It gives up after this long. |
| `follow` | bool | `false` | It stays over the moving target until its time is up (hovering over the player). |
| `hit_size` | Vector2 | `Vector2.ZERO` | Its hit on the way, this big (none: it only moves). |
| `fix_target` | bool | `true` | The place at the start stays its goal, wherever the player goes. Off: it keeps tracking. |

### 89. `MDSMoveShoot`

**Is a:** `MDSMoveShoot` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_shoot.gd`

It fires: a fan of shots, three in a row at where the player was, rocks falling from the ceiling after a puff of dust, bombs that bounce and go off.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveShoot**.

**Use it in your game:** `count` shots, `interval` apart, fanned out by `spread`. `from` and `aim` say where they come from and go; `homing` makes them turn, and `fuse` with `bounces` makes bombs.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `from` | From | `From.SELF` | _(not documented)_ |
| `aim` | Aim | `Aim.AT_PLAYER` | _(not documented)_ |
| `count` | int (range) | `3` | _(not documented)_ |
| `interval` | float (range) | `0.15` | Seconds between shots (0: all at once). |
| `windup` | float (range) | `0.3` | Seconds it holds still before the first shot: the warning. |
| `recovery` | float (range) | `0.3` | Seconds before it moves on after the last shot. |
| `spread` | float (range) | `14.0` | FAN_AT_PLAYER, and LOB_AT_PLAYER with more than one shot (a spray): degrees between shots. |
| `speed` | float (range) | `420.0` | _(not documented)_ |
| `drop` | float | `0.0` | Pull down on the shots (an arc). |
| `radius` | float | `10.0` | _(not documented)_ |
| `color` | Color | `Color(0.85, 0.5, 1.0)` | _(not documented)_ |
| `lifetime` | float (range) | `3.0` | _(not documented)_ |
| `passes_walls` | bool | `false` | They go through terrain. |
| `marker_time` | float (range) | `0.0` | Shots from the ceiling: seconds of warning at the spot before they fall. |
| `homing` | float (range) | `0.0` | Degrees a second each shot turns toward the player (0: straight). |
| `homing_seconds` | float (range) | `1.5` | Seconds a shot keeps turning toward the player. |
| **Bombs** | | | |
| `bounces` | int | `0` | How many times a shot comes back off the terrain. |
| `fuse` | float (range) | `0.0` | Seconds it sits before it goes off, once it has stopped (0: it isn't a bomb). |
| `knockable` | bool | `false` | The player can knock it away. |
| `burst_vertical` | bool | `true` | It goes off in a column (off: a row). |
| `burst_size` | Vector2 | `Vector2(60, 400)` | _(not documented)_ |

### 90. `MDSMoveZones`

**Is a:** `MDSMoveZones` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_zones.gd`

Places in the arena that warn, then hurt (`MDSCombatZone`): fireworks, columns rising from the floor, a slash at the player's spot, a trail left behind it. With `hits_to_break` they stay as walls for the player to cut down.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveZones**.

**Use it in your game:** Danger drawn on the arena before it hits: set `place`, `count` and `telegraph` (the time to get out). With `hits_to_break` the zones stay as walls to cut down.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `place` | Place | `Place.RANDOM_IN_ARENA` | _(not documented)_ |
| `count` | int (range) | `3` | _(not documented)_ |
| `interval` | float (range) | `0.15` | Seconds between one zone and the next. |
| `shape` | MDSCombatZone.Shape | `MDSCombatZone.Shape.CIRCLE` | _(not documented)_ |
| `size` | Vector2 | `Vector2(120, 120)` | CIRCLE: x is the diameter. BOX: x wide, y tall, grown from the floor or the ceiling it stands on. |
| `span_room` | bool | `false` | A BOX on the floor or the ceiling reaches the other side, however far that is (a wall). |
| `telegraph` | float (range) | `0.7` | Seconds of warning. |
| `active` | float (range) | `0.25` | Seconds it hurts. |
| `hits_to_break` | int | `0` | Hits it takes to break (0: it can't be hit, and goes when its time is up). |
| `clear_on_stagger` | bool | `true` | It goes when the enemy is staggered or dies. |
| `color` | Color | `Color(1.0, 0.75, 0.35)` | _(not documented)_ |
| `wait_until_gone` | bool | `false` | It ends only when the last zone is gone. Off: when the last one is placed. |
| `shake` | float | `0.0` | Shakes the camera when each goes off (pixels). |

### 91. `MDSMoveBeam`

**Is a:** `MDSMoveBeam` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_beam.gd`

A beam of light from a point: drawn faintly while it aims, then it burns along its whole length for `active` seconds. With `sweep` it turns while it burns, from high up down to the floor or across the arena.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveBeam**.

**Use it in your game:** A laser: `telegraph` is how long the aim shows, `active` how long it burns. `sweep` turns it while it burns; leave the player somewhere to stand.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `from` | MDSMove.Anchor | `MDSMove.Anchor.SELF` | Where it starts. |
| `offset` | Vector2 | `Vector2.ZERO` | _(not documented)_ |
| `aim` | Aim | `Aim.AT_PLAYER` | AT_PLAYER follows the player while it aims, and holds still just before it burns. |
| `angle` | float (range) | `0.0` | ANGLE: degrees, 0 forward, 90 straight down. Added to the other aims. |
| `sweep` | float (range) | `0.0` | Degrees it turns while it burns (forward and down are positive). |
| `length` | float (range) | `1400.0` | _(not documented)_ |
| `width` | float (range) | `36.0` | _(not documented)_ |
| `centered` | bool | `false` | It burns both ways from its point (a line through it). Off: one way, from its point. |
| `telegraph` | float (range) | `0.8` | Seconds of warning, while it aims. |
| `active` | float (range) | `0.5` | Seconds it burns. |
| `color` | Color | `Color(1.0, 0.95, 0.6)` | _(not documented)_ |
| `shake` | float | `0.0` | Shakes the camera when it starts burning (pixels). |

### 92. `MDSMoveWave`

**Is a:** `MDSMoveWave` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_wave.gd`

A shockwave that runs along the floor: from its feet after a slam, one way or both, or from the arena's walls toward each other. Jump it.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveWave**.

**Use it in your game:** After an `MDSMoveLeap` in a sequence it makes a slam to jump over. `size` is how high the jump must be; `from` can close waves in from the walls.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `from` | From | `From.SELF` | _(not documented)_ |
| `both_ways` | bool | `true` | From itself: both ways. Off: only the way it faces. |
| `speed` | float (range) | `520.0` | _(not documented)_ |
| `size` | Vector2 | `Vector2(60, 90)` | Wide, tall: it stands on the floor. |
| `distance` | float | `0.0` | Pixels it runs (0: to the arena's wall, or its middle from the walls). |
| `telegraph` | float (range) | `0.3` | Seconds it shows where it starts before it runs. |
| `color` | Color | `Color(1.0, 0.85, 0.5)` | _(not documented)_ |
| `shake` | float | `0.0` | Shakes the camera when it starts (pixels). |

### 93. `MDSMoveThrow`

**Is a:** `MDSMoveThrow` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_throw.gd`

It throws something that comes back (`MDSReturnShot`): a spinning blade that flies out and returns, a needle that hangs for a moment, then is pulled back to its hand.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveThrow**.

**Use it in your game:** A blade that hits on the way out and back: `distance` and `hang` say how far and how long it stays. With `wait_for_return` off the fighter goes on while it flies.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `aim` | Aim | `Aim.FORWARD` | _(not documented)_ |
| `speed` | float (range) | `760.0` | _(not documented)_ |
| `distance` | float (range) | `420.0` | Pixels it flies out. |
| `hang` | float (range) | `0.25` | Seconds it hangs at the far end. |
| `return_speed` | float | `0.0` | Speed on the way back (0: as it went out). |
| `height` | float | `0.0` | It leaves this far above (below 0) or below its middle. |
| `windup` | float (range) | `0.3` | Seconds it holds still before it throws: the warning. |
| `recovery` | float (range) | `0.2` | Seconds before it moves on, once it has thrown (and, with `wait_for_return`, caught). |
| `wait_for_return` | bool | `true` | It waits for it to come back before it does anything else. |
| `spins` | bool | `true` | It spins (a blade). Off: it points the way it goes (a needle). |
| `radius` | float | `14.0` | _(not documented)_ |
| `color` | Color | `Color(0.85, 0.9, 1.0)` | _(not documented)_ |

### 94. `MDSMoveOrbit`

**Is a:** `MDSMoveOrbit` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_orbit.gd`

Orbs that circle it, a shield that hurts to touch, then fly off: at the player, outward all around, or not at all (they fade when it is over).

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveOrbit**.

**Use it in your game:** A shield of orbs that then becomes an attack: `seconds` circling, then `launch`.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `count` | int (range) | `6` | _(not documented)_ |
| `orbit_radius` | float | `100.0` | Pixels from its middle. |
| `spin` | float | `240.0` | Degrees a second they turn. |
| `seconds` | float (range) | `1.4` | Seconds they circle before they fly. |
| `launch` | Launch | `Launch.AT_PLAYER` | _(not documented)_ |
| `launch_interval` | float (range) | `0.08` | Seconds between one orb flying off and the next (0: all at once). |
| `speed` | float (range) | `480.0` | _(not documented)_ |
| `recovery` | float (range) | `0.3` | Seconds before it moves on once the last has flown. |
| `radius` | float | `11.0` | _(not documented)_ |
| `color` | Color | `Color(0.55, 0.85, 1.0)` | _(not documented)_ |

### 95. `MDSMoveTrail`

**Is a:** `MDSMoveTrail` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_trail.gd`

Its move, leaving a trail behind it: flames along a dash, sparks after a leap. A zone is dropped every `spacing` pixels it travels, and lingers there for a while.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveTrail**.

**Use it in your game:** Put an `MDSMoveDash` or an `MDSMoveLeap` in `move` and its path burns for `linger` seconds.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `move` | MDSMove |  | _(not documented)_ |
| `spacing` | float (range) | `70.0` | Pixels between one zone and the next. |
| `shape` | MDSCombatZone.Shape | `MDSCombatZone.Shape.CIRCLE` | _(not documented)_ |
| `zone_size` | Vector2 | `Vector2(70, 70)` | _(not documented)_ |
| `telegraph` | float (range) | `0.15` | Seconds a zone warns before it hurts. |
| `linger` | float (range) | `0.8` | Seconds a zone hurts. |
| `color` | Color | `Color(1.0, 0.55, 0.25)` | _(not documented)_ |

### 96. `MDSMoveWind`

**Is a:** `MDSMoveWind` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_wind.gd`

A gust that pushes the player away, or a pull that drags them in, for a few seconds. It moves the player as an environment effect's wind does: never through a wall. It does no damage of its own. With a `MDSMove.look`, its streaks are a gust in the look's colors (embers, snow, sand...).

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveWind**.

**Use it in your game:** Run it in an `MDSMoveParallel` with shots or zones: the wind pushes the player toward them, or with `pull` in to the fighter.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `force` | float (range) | `420.0` | Pixels a second it moves the player. |
| `pull` | bool | `false` | It drags the player in. Off: it pushes them away. |
| `seconds` | float (range) | `1.5` | Seconds it blows. |
| `windup` | float (range) | `0.35` | Seconds of warning first (the streaks show). |
| `color` | Color | `Color(0.8, 0.9, 1.0, 0.35)` | _(not documented)_ |

### 97. `MDSMoveBurrow`

**Is a:** `MDSMoveBurrow` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_burrow.gd`

It digs in and hunts the player under the floor: a trail of dust follows them for `seconds`, then stops, warns, and it bursts out of the ground there with a column that hurts, and a hop.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveBurrow**.

**Use it in your game:** For worms and moles: `track_speed` is how well it follows, `telegraph` the moment to jump away.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `seconds` | float (range) | `1.2` | Seconds it hunts under the floor. |
| `track_speed` | float (range) | `420.0` | Pixels a second the dust follows the player. |
| `telegraph` | float (range) | `0.4` | Seconds the dust holds still, warning, before it bursts out. |
| `erupt_size` | Vector2 | `Vector2(110, 260)` | The column it bursts out with (wide, tall; on the floor). |
| `erupt_active` | float (range) | `0.3` | _(not documented)_ |
| `hop` | float | `520.0` | Upward speed as it comes out (0: it just stands there). |
| `color` | Color | `Color(0.75, 0.6, 0.4)` | _(not documented)_ |

### 98. `MDSMoveVanish`

**Is a:** `MDSMoveVanish` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_vanish.gd`

It leaves the fight and comes back elsewhere: under the floorboards, into the void, a teleport behind the player. While gone it can't be hit and doesn't hit. HIDE and SHOW split it around other moves (it fires from below, then rises): a stagger or death always brings it back.

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveVanish**.

**Use it in your game:** A teleport: `reappear_at` says where, `marker_time` how early the place shows. Use HIDE, then other moves, then SHOW, to attack while gone.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `mode` | Mode | `Mode.VANISH_AND_RETURN` | _(not documented)_ |
| `seconds` | float (range) | `0.6` | Seconds gone (VANISH_AND_RETURN), or until it counts as done (HIDE, SHOW). |
| `reappear_at` | MDSMove.Anchor | `MDSMove.Anchor.FLOOR_AT_PLAYER` | Where it comes back. |
| `offset` | Vector2 | `Vector2.ZERO` | _(not documented)_ |
| `marker_time` | float (range) | `0.4` | A mark shown where it will come back, for this long before it does (rattling boards, a ripple). |
| `marker_color` | Color | `Color(1, 1, 1, 0.5)` | _(not documented)_ |

### 99. `MDSMoveGuard`

**Is a:** `MDSMoveGuard` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_guard.gd`

It stands on guard: hits don't land for `seconds`. A hit in that time sets off its `riposte`, a move of its own (a dash into a flurry, a teleport behind the player).

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveGuard**.

**Use it in your game:** Punishes button mashing: the player who hits it in those `seconds` gets the `riposte`.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `seconds` | float (range) | `0.6` | _(not documented)_ |
| `riposte` | MDSMove |  | What it does when it is hit on guard. |
| `tint` | Color | `Color(0.75, 0.85, 1.0, 1.0)` | How it looks on guard. |

### 100. `MDSMoveSummon`

**Is a:** `MDSMoveSummon` → `MDSMove` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_summon.gd`

It calls others into the fight: adds that drop from the ceiling, or a partner, a second boss the fight won't end without (`partner`).

**Add it in Godot:** In the **Fight editor**: **Add a move** (or add a ready-made one from the **Move library**). In the inspector: a phase's or an enemy's `moves`, or a move that holds others, > **New MDSMoveSummon**.

**Use it in your game:** Set `scene` (or `enemy_script`) and `count`; `max_alive` keeps the room from filling up. With `partner` the summoned one is a second boss that must fall too.

**Inspector properties** (plus those of `MDSMove`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `scene` | PackedScene |  | What comes: a scene of an `MDSEnemy`... |
| `enemy_script` | Script |  | ...or a script of one, like `MDSFlyer`. |
| `properties` | Dictionary | `{}` | Set on each as it comes: its exports by name (`{"recipe": "swooper"}`). |
| `count` | int (range) | `1` | _(not documented)_ |
| `max_alive` | int | `0` | None come while this many it summoned are alive (0: no limit). |
| `at` | MDSMove.Anchor | `MDSMove.Anchor.CEILING_ABOVE_PLAYER` | _(not documented)_ |
| `scatter` | float | `200.0` | Each comes up to this far to either side, at random. |
| `offset` | Vector2 | `Vector2.ZERO` | _(not documented)_ |
| `marker_time` | float (range) | `0.4` | A mark shown where each comes, for this long first. |
| `marker_color` | Color | `Color(1, 1, 1, 0.5)` | _(not documented)_ |
| `wait_for_them` | bool | `false` | It waits until they are dead, or until `wait_seconds`. |
| `wait_seconds` | float (range) | `8.0` | _(not documented)_ |
| `partner` | bool | `false` | The fight goes on until it falls too, and a stagger doesn't kill it. |

### 101. `MDSMoveCondition`

**Is a:** `MDSMoveCondition` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_condition.gd`

A question about the fight, for `MDSMove.when` and `MDSMove.cancel_when`. Extend it and override `_test` for your own.

**Add it in Godot:** In a move's `when` or `cancel_when`: **Add Element** > **New MDSMoveCondition**, or the conditions of the selected move in the **Fight editor**.

**Use it in your game:** A close attack asks PLAYER_NEAR with `value` 150, a finisher HEALTH_BELOW with 0.3, an anti-air PLAYER_IN_AIR. `invert` asks the opposite.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `kind` | Kind | `Kind.ALWAYS` | _(not documented)_ |
| `value` | float | `0.0` | Pixels (NEAR, FAR, ABOVE, BELOW), a share of its health from 0 to 1 (HEALTH_BELOW), a phase (PHASE_AT_LEAST), seconds (HIT_WITHIN), a count (SUMMONS_BELOW), a chance from 0 to 1 (CHANCE). |
| `flag` | StringName | `&""` | The flag's name (FLAG; see `MDSMoveCue`). |
| `invert` | bool | `false` | Asks the opposite. |

### 102. `MDSMoveLook`

**Is a:** `MDSMoveLook` → `MDSFightFX` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_move_look.gd`

How one move looks (`MDSMove.look`): what its zones, beams, shockwaves and trails are made of (`area`: fire, ice, lava, acid...), what its shots are (`shot`: fireballs, acid bubbles, ice shards...), and, as an `MDSFightFX`, which `MDSAttackFX` effects it plays and in which colors. Each part is a shader in `gameplay/shaders/moves/` or `gameplay/shaders/attacks/`, so any look goes on any move.

A move with no look of its own takes the look of the move that holds it (a sequence's look is all its moves'), else the fighter's `MDSEnemy.fight_fx`, else plain shapes. What a look leaves empty comes from there too. Presets (`PRESETS`) fill one in:

```gdscript
var spit := MDSMoveLibrary.make("acid_spit")         # already in its own look (acid)
spit.look = MDSMoveLook.make("ice")                  # now frost
spit.look.shot = "fireball"                          # with fireballs
boss_phase.moves.look = MDSMoveLook.make("lava")     # a whole tree at once
```

**Add it in Godot:** On a move's `look`: **New MDSMoveLook**, or the **Look** section of the **Fight editor**.

**Use it in your game:** Pick a `preset` (fire, ice, lava, acid...) and change what you like. Set on a sequence or a pick it dresses every move in it.

**Inspector properties** (plus those of `MDSFightFX`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `preset` | String | `""` | The preset it was made from (`apply_preset`), for the editor. Changing it changes nothing else. |
| `area` | String | `""` | What its zones, beams, shockwaves and trails are made of (empty: plain shapes). |
| `shot` | String | `""` | What its shots are (empty: plain glowing balls). |
| `warning` | String | `"stripes"` | How its areas warn before they hurt. |
| `flow` | float (range) | `1.0` | How fast its areas flow and burn. |
| `grain` | float (range) | `1.0` | How fine the grain of fire, ice, lava and acid is. |
| `edge` | float (range) | `0.5` | How ragged the edges of its areas are. |

### 103. `MDSFightFX`

**Is a:** `MDSFightFX` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_fight_fx.gd`

How a fighter's moves look: which `MDSAttackFX` shader effect each kind of moment plays, and in which colors. Set on an `MDSEnemy` (`MDSEnemy.fight_fx`), it lights up every move it does: a cut swings `swing`, a dash streaks `dash`, a landing slam bursts `heavy`, firing a shot, throwing a blade, calling an add or a gust flares `cast`, a zone, beam or shockwave going off plays `zone`, vanishing and coming back plays `vanish`, a guard `guard` and a roar `roar`. Its hits land with `hit`. Its zones and shots are drawn in its colors (`tint_hazards`). Each combat style has one (`MDSCombatStyles.fx_of`). An effect left empty plays nothing.

```gdscript
var fx := MDSFightFX.new()
fx.color = Color("#fff1a8")
fx.glow = Color("#ff6a1a")
fx.swing = "spin_slash"
fx.zone = "fire_burst"
enemy.fight_fx = fx
```

**Add it in Godot:** On an enemy's or a boss's `fight_fx`: **New MDSFightFX**.

**Use it in your game:** One set of effects and colors for the whole fighter. A combat style brings its own, so set this when you build a fight yourself.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `swing` | String | `""` | Melee cuts and armed dashes (`MDSMoveStrike`, `MDSMoveDash`): played as it swings. |
| `dash` | String | `""` | Behind a dash, following it. |
| `heavy` | String | `""` | A landing slam, an eruption from the floor, a shockwave set off. |
| `cast` | String | `""` | At the fighter or the muzzle as it fires, throws, calls an add or a gust. |
| `zone` | String | `""` | Where a zone, a beam or a bomb's blast goes off. |
| `vanish` | String | `""` | Where it vanishes and comes back, digs in and bursts out. |
| `guard` | String | `""` | As it goes on guard. |
| `roar` | String | `""` | A roar, an enrage, a phase's opening shake. |
| `hit` | String | `""` | Where its hits land (empty: by the damage type, see `MDSAttackFX.hit_for`). |
| `color` | Color | `Color(0, 0, 0, 0)` | The hot middle of its effects (transparent: an enemy's, or the effect's own)... |
| `glow` | Color | `Color(0, 0, 0, 0)` | ...and the light round them. |
| `intensity` | float (range) | `1.0` | How strongly they glow (their shaders' intensity). |
| `tint_hazards` | bool | `true` | Its zones' warnings and its shots are drawn in `glow`. |

### 104. `MDSCombatZone`

**Is a:** `MDSCombatZone` → `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_combat_zone.gd`

A place that warns, then hurts: drawn faintly for `telegraph` seconds, then its hit is on for `active_time`. Left by `MDSMoveZones`, and by a `MDSBossShot` when it goes off. With `hits_to_break` the player can cut it down. With no `attack` it is only a mark. With a `look` that has an area, it is drawn in it (fire, ice, lava...): its warning first, then the real thing.

**Add it in Godot:** Made by `MDSMoveZones`, bombs and trails while the fight runs. In your own scene or code: **Add Child Node** > search `MDSCombatZone`.

**Use it in your game:** Set these on the move that makes it. By hand it makes a trap that warns first: give it an `attack` and a `telegraph`.

**Inspector properties** (plus those of `MDSHitbox`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `shape` | Shape | `Shape.CIRCLE` | _(not documented)_ |
| `size` | Vector2 | `Vector2(120, 120)` | CIRCLE: x is the diameter. |
| `telegraph` | float | `0.7` | _(not documented)_ |
| `active_time` | float | `0.25` | _(not documented)_ |
| `hits_to_break` | int | `0` | Hits it takes to break (0: it can't be hit). |
| `clear_on_stagger` | bool | `true` | It goes when the enemy that left it is staggered or dies. |
| `color` | Color | `Color(1.0, 0.75, 0.35)` | _(not documented)_ |
| `anchor_top` | bool | `false` | A BOX hangs from here: its top edge is where it was put. |
| `anchor_bottom` | bool | `false` | A BOX stands here: its bottom edge is where it was put. |
| `shake` | float | `0.0` | Shakes the camera when it goes off (pixels). |

### 105. `MDSBossShot`

**Is a:** `MDSBossShot` → `MDSProjectile` → `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_boss_shot.gd`

A shot with more to it than `MDSProjectile`: it comes back off the walls `bounces` times, can stop and go off after `fuse` seconds into zones (`burst`), and the player can knock it away before then (`knockable`). Fired by `MDSMoveShoot`. With a `look` that has a shot, it is drawn in it (a fireball, an acid bubble...), and what it goes off into in the look's area.

**Add it in Godot:** Made by `MDSMoveShoot` while the fight runs; you don't place it.

**Use it in your game:** Set these on the move that fires it. Extend it for a shot with a behaviour of its own.

**Inspector properties** (plus those of `MDSProjectile`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `bounces` | int | `0` | How many times it comes back off the terrain. After that it stops (`fuse` > 0) or is gone. |
| `fuse` | float | `0.0` | Seconds after it stops until it goes off. 0: it is gone instead of stopping. |
| `burst_vertical` | bool | `true` | It goes off into these: a `MDSCombatZone` for each direction, up and down or to the sides. |
| `burst_size` | Vector2 | `Vector2(60, 400)` | _(not documented)_ |
| `burst_color` | Color | `Color(1.0, 0.8, 0.45)` | _(not documented)_ |
| `knockable` | bool | `false` | _(not documented)_ |
| `ignore_terrain` | bool | `false` | It flies through terrain, whatever it hits. |
| `fuse_left` | float | `0.0` | Seconds the player can still knock it away after it stops. |
| `homing` | float | `0.0` | Degrees a second it turns toward `target` (0: it flies straight). |
| `homing_seconds` | float | `1.5` | Seconds it keeps turning toward its target, then it flies straight. |

### 106. `MDSReturnShot`

**Is a:** `MDSReturnShot` → `MDSBossShot` → `MDSProjectile` → `MDSHitbox` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_return_shot.gd`

A thrown blade or needle: it flies `distance`, slows, hangs for `hang` seconds, then comes back to whoever threw it and is gone. It goes through walls and can hit on the way out and on the way back. Thrown by `MDSMoveThrow`.

**Add it in Godot:** Made by `MDSMoveThrow` while the fight runs; you don't place it.

**Use it in your game:** Set these on the move that throws it.

**Inspector properties** (plus those of `MDSBossShot`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `distance` | float | `420.0` | Pixels it flies out. |
| `hang` | float | `0.25` | Seconds it hangs at the far end. |
| `return_speed` | float | `0.0` | Speed on the way back (0: as it went out). |
| `spins` | bool | `true` | It spins as it flies (a blade). Off: it points the way it goes (a needle). |

## 6. Building rooms: terrain and scenery

What rooms are made of. Mostly painted with the Room view, but every piece is a node or resource you can edit in the Inspector.

### 107. `MDSFreeform`

**Is a:** `MDSFreeform` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_freeform.gd`

Freeform terrain: a closed outline drawn with curves instead of tiles, for organic caves (rounded ledges, bulging moss walls, arches). The scene stores only the control points and an `MDSFreeformStyle`; the visuals and collision are built when the node enters the tree, in the editor and in the game:
- a textured fill (repeating), an outline,
- strips along edges facing up (moss, grass), down (drips, roots) and sideways (cliff faces: the style's wall edges, found by `wall_runs`),
- clumps from the style's stamp set scattered along those edges (on cliff faces, turned to face out),
- with `solid`, a StaticBody2D with the exact curved collision, on the style's collision layers, one-way for ledges (see `MDSFreeformStyle.role`). Made by the Room view's Freeform tool; can also be edited in the inspector.

A shape that continues into another one along a vertical line (Trace drawing cuts rock in two around a cave, since a shape has no holes) lists those lines' x (its own coordinates) in the metadata `mds_seams`; no outline is drawn along them.

An outline that crosses itself can't be filled or collided with: in the editor it is drawn red and reported (see `is_outline_simple`); the Room view's Repair fixes it.

**Add it in Godot:** Drawn with the **Room view** (Freeform tool, Trace drawing), or Scene dock > **Add Child Node** > search `MDSFreeform` under the room's `Freeform` node.

**Use it in your game:** Curved terrain with exact collision. Draw it with the Room view's Freeform tool, or let **Convert to freeform** turn a blockout into it. In the Inspector: `points` (the outline), `style` (an `MDSFreeformStyle`: the look and whether it's solid, a one-way ledge or decoration), `smooth`, and a collision override for a single shape.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `points` | PackedVector2Array | `[]` | The outline's control points. |
| `style` | MDSFreeformStyle |  | Its look and collision role (`MDSFreeformStyle`). |
| `solid` | bool | `true` | Collides (terrain). Off for backgrounds and foregrounds. |
| `smooth` | bool | `true` | Round the outline through the points (Catmull-Rom). Off: straight edges. |
| `edge_clumps` | bool | `true` | Scatter the style's clumps along the edges. |
| `seed_value` | int | `0` | Seed for its random details (edge clumps). |
| **Collision override** | | | |
| `override_collision` | bool | `false` | Use the settings below instead of the style's role, layers and one-way. |
| `role` | MDSFreeformStyle.Role | `MDSFreeformStyle.Role.TERRAIN` | _(not documented)_ |
| `collision_layer` | int (flags_2d_physics) | `1` | _(not documented)_ |
| `collision_mask` | int (flags_2d_physics) | `1` | _(not documented)_ |
| `one_way` | bool | `false` | One-way collision (with the override): a ledge jumped up through. |
| `one_way_margin` | float | `16.0` | _(not documented)_ |

### 108. `MDSFreeformStyle`

**Is a:** `MDSFreeformStyle` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_freeform_style.gd`

Look of an `MDSFreeform` shape: a repeating fill texture, textured strips along its top edges (moss, grass...), undersides (drips, roots) and cliff faces (the steep edges between them), an outline, and clumps scattered along the edges from an `MDSStampSet`. Without textures the colors are used, so a style works with no art at all.

Save styles as `*.freeform.tres`: the Room view lists every such file in the project.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSFreeformStyle` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSFreeformStyle**).

**Use it in your game:** The look of freeform terrain: fill texture or colour, outline, grass on top, roots underneath, a strip and clumps on cliff faces, edge clumps from a stamp set, and its role (terrain, one-way platform, decoration) and collision layers. The asset packs ship ready styles (`asset_packs/*/freeform/styles/*.tres`).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `display_name` | String | `""` | _(not documented)_ |
| **Fill** | | | |
| `fill_texture` | Texture2D |  | _(not documented)_ |
| `fill_color` |  | `Color("#2a3442")` | _(not documented)_ |
| `fill_scale` | float | `1.0` | World pixels per fill texture pixel (2 = texture drawn twice as big). |
| **Outline** | | | |
| `outline_color` |  | `Color("#080b10")` | _(not documented)_ |
| `outline_width` | float | `3.0` | _(not documented)_ |
| **Top edges** | | | |
| `top_texture` | Texture2D |  | Strip along edges that face up (within top_angle of straight up). The texture's top row is the outside. |
| `top_color` |  | `Color("#58a83e")` | _(not documented)_ |
| `top_width` | float | `0.0` | _(not documented)_ |
| `top_inset` | float | `6.0` | How far the strip's center sits inside the shape (px). |
| `top_angle` | float (range) | `55.0` | _(not documented)_ |
| **Bottom edges** | | | |
| `bottom_texture` | Texture2D |  | Strip along edges that face down. The texture's top row is the inside. |
| `bottom_color` |  | `Color("#0b0f15")` | _(not documented)_ |
| `bottom_width` | float | `0.0` | _(not documented)_ |
| `bottom_inset` | float | `4.0` | _(not documented)_ |
| **Wall edges** | | | |
| `wall_texture` | Texture2D |  | Strip along the steep edges between the tops and the bottoms (cliff faces), 0 width = none. The texture's top row is the outside, as on top edges: a top strip works here too. |
| `wall_color` |  | `Color("#2f3a2a")` | _(not documented)_ |
| `wall_width` | float | `0.0` | _(not documented)_ |
| `wall_inset` | float | `6.0` | How far the strip's center sits inside the shape (px). |
| **Clumps** | | | |
| `stamp_set` | MDSStampSet |  | _(not documented)_ |
| `top_clumps` | String | `""` | Stamp category scattered along top edges ("" = none). |
| `bottom_clumps` | String | `""` | Stamp category hung under bottom edges ("" = none). |
| `wall_clumps` | String | `""` | Stamp category grown out of wall edges, turned to face out ("" = none). |
| `clump_spacing` | float | `56.0` | Average distance between clumps (px). |
| `clump_scale` |  | `Vector2(0.7, 1.1)` | _(not documented)_ |
| **Material** | | | |
| `fill_material` | Material |  | A material for the fill (a shader skin: lit stone, ice, lava...). The fill texture and color still reach it as TEXTURE and COLOR. |
| `edge_material` | Material |  | A material for a band along the edges: a mesh `edge_inside` px into the shape and `edge_outside` px out of it, with UV.x along the edge (px), UV.y across it (0 at the outline, 1 at the inner edge, negative outside) and COLOR.r/g telling which way it faces (see `MDSEdgeBand`). The addon's shaders/terrain_skin.gdshader is an example. |
| `edge_inside` | float | `34.0` | _(not documented)_ |
| `edge_outside` | float | `30.0` | _(not documented)_ |
| `skip_edges_on_grid` | enum | `Vector2.ZERO` | Edges lying on lines of this grid (x = k * grid.x, y = k * grid.y, in the room's coordinates) get no band: where rock meets the room's outer boundary and runs on into the next room. Zero: every edge has one. |
| **2.5D** | | | |
| `extrude` | bool | `true` | Extruded by MDSDepth25D (solid terrain and platforms only). |
| `depth_side_color` |  | `Color(0, 0, 0, 0)` | Color of the extruded sides (alpha 0: the fill color, darkened). |
| `depth_top_color` |  | `Color(0, 0, 0, 0)` | Color of the receding top surfaces (alpha 0: the fill blended with the top color). |
| **Collision** | | | |
| `role` | Role | `Role.TERRAIN` | Terrain, platform or decoration (see `Role`). |
| `collision_layer` | int (flags_2d_physics) | `1` | Physics layers the shape's body is on. |
| `collision_mask` | int (flags_2d_physics) | `1` | Physics layers the shape's body detects. |
| `one_way` | bool | `false` | Collide only from above: bodies jump up through the shape and land on its top, like a ledge. Usually set with the Platform role. |
| `one_way_margin` | float | `16.0` | How deep (px) a body may sink into a one-way shape and still be pushed up onto it. |
| **Defaults** | | | |
| `solid` | bool | `true` | Collide by default (terrain) or not (backgrounds, foregrounds). |
| `default_layer` | String | `"terrain"` | Layer new shapes of this style go to: "terrain", "back" or "front". |

### 109. `MDSStampSet`

**Is a:** `MDSStampSet` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_stamp_set.gd`

Large sprites placed freely (not on the tile grid): moss clumps, leaf clusters, hanging moss, background bubbles, foreground silhouettes... One texture with regions, each with a category and an anchor (the point that sits on the spot you click, e.g. the bottom of a clump that grows up from an edge).

Save sets as `*.stamps.tres`: the Room view lists every such file.

A placed stamp remembers the set it came from (the metadata `mds_stamp_set`, the set's path, beside `mds_stamp`, its region). When the set changes (its sheet redrawn, regions moved, anchors changed), the Stamps tool's **Refresh placed** (or `MDSRoomPainter.refresh_stamps()`, or the MCP tool `mds_room_stamps_refresh`) points the room's stamps at it again: texture, region and anchor from the set; position, size and angle kept.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSStampSet` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSStampSet**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `display_name` | String | `""` | _(not documented)_ |
| `texture` | Texture2D |  | _(not documented)_ |
| `regions` | Array[Rect2] | `[]` | _(not documented)_ |
| `categories` | PackedStringArray | `[]` | _(not documented)_ |
| `anchors` | PackedVector2Array | `[]` | Per region, 0..1 inside the region (0.5, 1 = bottom center). |

**Use it in your game:** Pick a set in the Room view's **Stamps** tool and click to place its sprites in the StampsBack, StampsFront or StampsForeground group. With **Along a path**, drag a stroke instead: on release the category's sprites are laid along it end to end, turned with it (**Turn**, never more than 70 degrees), picked by how steep it is there (**By slope**: the set's `ledge`, `ground`, `floor`... categories on the flat and, turned, on slopes; `cliff`, `column`, `pillar`... upright and stacked on walls), standing on the stroke (rocks, plants) or hanging from it (**Hang**: terrain pieces whose top is the ground's surface). With **Random** off, only the sprite picked in the list is laid, unflipped, at the Size. One stroke is one undo step. **Collision** makes the stamps placed from then on solid or one-way platforms (`MDSSolidStamp`). From code: `MDSRoomPainter.add_stamps_along()` (its options are `MDSPathStamps`'); from an AI client: `mds_room_stamp_path`.

### 110. `MDSAnimatedProp`

**Is a:** `MDSAnimatedProp` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_animated_prop.gd`

An animated object of a room: a tree swaying, a bush, a lamp flickering, a banner. Its art is an `MDSCharacterAnimations` made from spritesheets, picture frames or an Aseprite file, as the player's and the enemies' are. It plays in one of three modes: `ALWAYS` loops `animation` (`idle`) whatever passes; `ON_PASS` rests on its first frame and plays `pass_animation` (`pass`) while a body of `pass_groups` (the player, an enemy, a boss) is in its box; `MIXED` loops `animation` and plays `pass_animation` while something passes through. A body sets it off only while it moves (faster than `min_speed`) or acts in it: its `Attacks` attacks, its `Visual` shows a move, or its own `mds_is_acting()` says so. A looping pass animation repeats while one does, and ends its round when none does. It draws itself, in the editor too. Save its animations as `*.animated.tres`: the Room view's Animated tool lists them.

**Add it in Godot:** Room view > **Animated** tool > **New...** (or pick one) and click in the room: it goes in the **Animated (background)** or **Animated (foreground)** layer. Or Scene dock > **Add Child Node** > search `MDSAnimatedProp`, then **Set up animations...** in the Inspector.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `animations` | MDSCharacterAnimations |  | Its art: spritesheets and an animation for each of its keys (`idle`, `pass`). |
| `mode` | Mode | `Mode.MIXED` | How it plays: all the time (`ALWAYS`), only while something passes through it (`ON_PASS`), or both (`MIXED`). |
| `animation` | StringName | `&"idle"` | The animation it loops (it plays the nearest one it has when it has no such animation). |
| `pass_animation` | StringName | `&"pass"` | Played while a body of `pass_groups` passes through it. `ON_PASS` plays `animation` instead when it has no such animation; `MIXED` goes on looping. |
| `pass_groups` | PackedStringArray | `["player", "enemy", "boss"]` | The groups of the bodies that pass through it ("enemy" is every enemy, bosses too). |
| `min_speed` | float (range) | `20.0` | How fast (px/s) a body must move in it to set it off; one acting sets it off however fast it goes. 0: being in it is enough, even standing still. |
| `speed` | float (range) | `1.0` | How fast it plays (1: at the animation's own fps). |
| `random_start` | bool | `true` | Starts on a frame of its own, so a row of them doesn't move in step. |
| `flip_h` | bool | `false` | Drawn mirrored. |
| `anchor` | Vector2 | `Vector2(0.5, 1.0)` | The point of the picture on the node's position, 0..1 (0.5, 1: the bottom middle, it stands there). |
| **Editor** | | | |
| `preview_in_editor` | bool | `true` | Animate it in the editor (off: it shows its first frame there). |

**Signals** (Node dock > Signals, to connect): `body_passed_in(body: Node2D)`, `body_passed_out(body: Node2D)`

### 111. `MDSSolidStamp`

**Is a:** `MDSSolidStamp` → `Sprite2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_solid_stamp.gd`

A stamp that collides: solid ground or a one-way platform, its shape traced from the opaque part of its region (see `MDSStampCollision`), so a rock or ledge piece placed as a stamp is terrain the player stands on. The outline is cleaned for physics: thin wisps (leaves, roots, grass) are left out, it is simplified, crossings are untied and specks dropped; a part Godot still can't split into convex shapes collides by its edges, so a solid stamp always collides. Its body (on collision layer 1, the terrain's) is built when the stamp enters the tree, in the editor and in the game, and is kept through undo and saving.

**Add it in Godot:** Room view > **Stamps** tool > set **Collision** to *solid* or *platform*, then click, or drag **Along a path**: the stamps placed get this script and the metadata `mds_stamp_collision` (`"solid"` or `"platform"`). From code, `MDSStampCollision.set_mode(sprite, mode)` turns it on or off (`"none"`); the MCP tools `mds_room_place` and `mds_room_stamp_path` take `collision`.

**Use it in your game:** Ground built from stamps: lay a terrain sheet's ledge and cliff pieces along a path with Collision *solid* and the player walks on them; *platform* makes ledges jumped up through. It has no Inspector properties of its own (the Sprite2D's apply); `get_collision_mode()` returns `"solid"`, `"platform"` or `"none"`.

### 112. `MDSDrawing`

**Is a:** `MDSDrawing` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_drawing.gd`

A picture placed in a room as it is drawn: what the Room view's Trace drawing makes with "The drawing itself", or any image. The `region` of `texture` is drawn from this node's origin, scaled and turned by its transform.

Colors can be cut out: each pixel goes with the nearest of `keep_colors` and `cut_colors`, and is transparent when that is a cut one. Trace drawing cuts out the paper around a drawing, and splits it into pictures at three depths (behind the terrain, at the terrain's depth and in front of everything), each keeping the colors of its layer. The cut is a shader (shaders/drawing_cutout.gdshader) on an internal sprite, so the scene stores only these values.

A drawing has no collision: Trace drawing gives the terrain in it invisible freeform shapes (see `MDSFreeform`).

**Add it in Godot:** Drawn with the **Room view** (Freeform tool, Trace drawing), or Scene dock > **Add Child Node** > search `MDSDrawing` under the room's `Freeform` node.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `texture` | Texture2D |  | _(not documented)_ |
| `region` |  | `Rect2()` | The part of `texture` shown (px). Empty: all of it. |
| `keep_colors` |  | `PackedColorArray()` | Colors that stay. |
| `cut_colors` |  | `PackedColorArray()` | Colors made transparent where they are nearer than every kept color. |
| `softness` | float (range) | `0.35` | 0: a hard cut halfway between a kept and a cut color; 1: soft across the blend between them. |

### 113. `MDSBackdropView`

**Is a:** `MDSBackdropView` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_backdrop_view.gd`

Draws an `MDSBackdrop` behind a room: the sky over the whole view and the planes behind the room are drawn off screen in a `SubViewport` at `MDSBackdrop.resolution` of the screen, looking through the same camera, and shown scaled up on a `CanvasLayer` far below the room's. Being a world of its own, the distance is never drawn into the room's world, and a dark room's darkness (lights, CanvasModulate on the room's canvas) doesn't reach it. Foreground planes are drawn in the room's world, in front of it.

Place it at the room's top-left corner with `room_size` its size (`MDSWorldGame` does this, with the backdrop of the room, of its area, or of the world). A plane of depth d moves at d of the camera's speed, around the room's middle.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSBackdropView`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `backdrop` | MDSBackdrop |  | The backdrop drawn (rebuilt when set). |
| `room_size` |  | `Vector2(1152, 648)` | Size of the room the planes are laid out around (its middle is where they rest). |
| `room` | Node |  | For `MDSBackdrop.sample_palette`: the room whose terrain colors tint the haze. |

### 114. `MDSBackdrop`

**Is a:** `MDSBackdrop` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_backdrop.gd`

The distance behind the rooms: a sky gradient and planes of art at increasing depths (`MDSBackdropLayer`), drawn by an `MDSBackdropView`. Made only of resources, so asset packs and the world file (per area or per room) can supply them. Save as `*.backdrop.tres`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSBackdrop` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSBackdrop**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `display_name` | String | `""` | _(not documented)_ |
| `sky` | Gradient |  | The sky over the whole view, top (offset 0) to bottom (offset 1). |
| `layers` | Array[MDSBackdropLayer] | `[]` | Planes, farthest first. |
| `resolution` | float (range) | `0.5` | The distance is drawn off screen at this share of the screen's resolution and scaled up: it is soft anyway, and many translucent layers cost much less at half size. |
| `sample_palette` | bool | `false` | Mix the room's terrain colors (its freeform styles) into the haze, so the distance takes the room's palette. |
| `palette_mix` | float (range) | `0.3` | _(not documented)_ |

### 115. `MDSBackdropLayer`

**Is a:** `MDSBackdropLayer` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_backdrop_layer.gd`

One plane of an `MDSBackdrop`: art at a depth, scrolling at a fraction of the camera's speed, drawn smaller, hazier and greyer the farther back it is.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSBackdropLayer` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSBackdropLayer**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `source` | Source | `Source.TEXTURE` | _(not documented)_ |
| `texture` | Texture2D |  | Source TEXTURE: an image repeated along the plane (every `spacing` px). |
| `stamp_set` | MDSStampSet |  | Source STAMPS: stamps of a category scattered along the plane. |
| `stamp_category` | String | `""` | _(not documented)_ |
| `stamp_density` | float | `4.0` | Stamps per 1000 px of plane. |
| `stamp_scale` |  | `Vector2(0.8, 1.2)` | Random size of each stamp (min, max). |
| `scene` | PackedScene |  | Source SCENE: a scene placed on the plane (repeated with `repeat`). |
| **Depth** | | | |
| `depth` | float (range) | `0.3` | How the plane moves: 0 stays on the screen (infinitely far, like the sky), 1 moves with the room, above 1 runs faster than the camera (in front of the room). |
| `scale` | float | `1.0` | Size of the art (farther planes are usually drawn smaller). |
| `offset` | enum | `Vector2.ZERO` | Where the art sits on the plane, from the room's middle at rest (plane px). Positive y: lower. |
| `repeat` | bool | `true` | Repeat the art sideways so the view never runs off its edge. |
| `spacing` | float | `0.0` | Distance between repeats (0: the texture's width). |
| `jitter` | float | `0.0` | Random vertical shift of each stamp (px). |
| `foreground` | bool | `false` | Drawn in front of the room (at full resolution, in its world) instead of behind it. |
| `seed_value` | int | `0` | _(not documented)_ |
| **Look** | | | |
| `haze_color` |  | `Color(0.55, 0.6, 0.55)` | Color the plane is mixed toward (the air between it and the viewer). |
| `haze` | float (range) | `0.3` | _(not documented)_ |
| `tint` | enum | `Color.WHITE` | Multiplies the art's colors after `desaturate`. |
| `desaturate` | float (range) | `0.0` | Greys the art out (0 = its own colors), so borrowed art takes the scene's colors. |
| `alpha` | float (range) | `1.0` | _(not documented)_ |
| `sway` | float (range) | `0.0` | Sway in a slow draught (hanging things sway more the farther they hang). |

### 116. `MDSDepth25D`

**Is a:** `MDSDepth25D` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_depth_25d.gd`

2.5D for flat rooms, made only of their own 2D art. Add one to a room (or turn on `depth_25d` in the world settings and `MDSWorldGame` adds one to every room). Every frame it reads where the camera looks and fakes depth around that point:
- `Extruded terrain`: every wall, floor and platform gets the side faces of a solid block, running back toward the vanishing point (the middle of the view), so they swing as the camera moves. Solid freeform shapes (Terrain and Platform roles, styles with `MDSFreeformStyle.extrude`), the collision of tile layers, and static bodies. Decorations and background/foreground shapes are never extruded.
- `Tilted floors`: the tops of floors and ledges become planes receding into the screen, paved in perspective.
- `Light`: faces are lit from the key light and fall off with distance from the player; the view darkens away from the player and toward its edges.
- `Shadows`: bodies in `shadow_groups` cast soft shadows on the ground under them that spread and fade as they rise. Nothing here collides: it's all drawing. Colors come from the freeform styles (their fill and top textures or colors, or `MDSFreeformStyle.depth_side_color`), and from the tileset's art for tiles. No dependency on MetSys or game classes.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSDepth25D`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `style` | MDSDepthStyle |  | How the depth looks. Empty: the defaults of `MDSDepthStyle`. |
| `sources` | Array[Node] | `[]` | Nodes whose terrain is extruded. Empty: the parent (the room). |
| `player` | Node2D |  | The body the light follows. Empty: the first node in `player_group`. |
| `player_group` | StringName | `&"player"` | _(not documented)_ |
| `shadow_groups` | Array[StringName] | `[&"player", &"enemy"]` | Bodies (CharacterBody2D, RigidBody2D) in these groups cast shadows. |
| `extrude_tiles` | bool | `true` | _(not documented)_ |
| `extrude_bodies` | bool | `true` | _(not documented)_ |
| `light_falloff` | bool | `true` | _(not documented)_ |
| `preview_in_editor` | bool | `false` | Run in the editor (the Room view's 2.5D preview). Off: the node only works in the game. |
| `room_camera` | MDSRoomCamera |  | Where the camera looks, from an `MDSRoomCamera` (empty: the viewport's camera). |

### 117. `MDSDepthStyle`

**Is a:** `MDSDepthStyle` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_depth_style.gd`

How `MDSDepth25D` fakes depth: how far walls reach back, how faces are lit, how dark the view gets away from the player, shadows and floor paving. Save as a .tres to share it, or leave the node's style empty for these defaults.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSDepthStyle` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSDepthStyle**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| **Extrusion** | | | |
| `depth_x` | float (range) | `0.10` | How far back walls reach, as a fraction of the way to the vanishing point (the middle of the view), sideways... |
| `depth_y` | float (range) | `0.20` | ...and up and down: deeper, so floors read as planes without side walls turning into tunnels. |
| `face_z` | int | `-7` | Draw order of the faces and shadows: behind the terrain and the stamps on it (plants, ivy: the Room view's StampsBack group is at z -6), in front of background shapes (FreeformBack, z -8), which stand farther back than the floor planes. |
| **Lighting** | | | |
| `light_dir` |  | `Vector2(0, -1)` | Where the key light comes from (faces turned toward it are lit, the others shaded). |
| `light_reach` | float | `900.0` | Faces this far (px) from the player are at their darkest. |
| `light_inner` | float | `260.0` | The view darkens from this distance (px) around the player... |
| `light_dark` |  | `Color(0.66, 0.66, 0.74)` | ...to `light_dark` at `light_reach`. |
| `vignette` | float (range) | `0.3` | How much the view darkens toward its edges (0 = no vignette). |
| `light_z` | int | `25` | Draw order of the light falloff and vignette (multiplied over everything below it). |
| **Shadows** | | | |
| `shadow_strength` | float (range) | `0.7` | Opacity of the soft shadow under a body standing on the ground (they spread and fade as it rises). |
| `shadow_mask` | int (flags_2d_physics) | `1` | Physics layers the shadows fall on. |
| **Floors** | | | |
| `paving` | float | `44.0` | Distance (px) between the paving joints of floor tops. |
| `floor_courses` | int (range) | `3` | Courses of paving across a floor's depth. |
| `joints` | float (range) | `0.55` | Strength of the joint lines (0 = plain faces). |
| **Colors** | | | |
| `plain_side` |  | `Color(0.32, 0.31, 0.3)` | Sides and tops of terrain that has no freeform style (tile layers, static bodies). |
| `plain_top` |  | `Color(0.42, 0.42, 0.36)` | _(not documented)_ |
| `plain_joint` |  | `Color(0.08, 0.08, 0.07)` | _(not documented)_ |

### 118. `MDSStyleProfile`

**Is a:** `MDSStyleProfile` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/core/style_profile.gd`

How a generated area feels: how many rooms, how big, how many loops and routes, what kind of gates, how far keys sit from their locks, how often saves come. Two presets: `flowing` (few big rooms, one main route, ability gates, a save before each hard run, an escape run at the end), `interlocked` (many screen-sized rooms, loops and parallel routes, keys and levers as well as abilities, shortcuts back to benches, more dead ends and optional rooms) and `screens` (rooms of whole screens, as hand-made platformer rooms: one screen, a row of them or a column, walled all round and filled edge to edge, their openings lined up with the screen grid) and `hybrid` (rooms of whole screens built from blocks and shafts, after Dead Cells' hybrid approach, see `MDSHybridRooms`). `MDSProgressionGenerator` and `MDSDungeonGenerator` read it.

Its Tiles (`room_tileset`, `looks`, `accent`, `frame`) say which tiles the area's rooms are painted with, a look picked for each room (see `MDSRoomLooks`).

Room sizes are in screens (the world's default room size); the generators turn them into paint cells.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDSStyleProfile`, or **New MDSStyleProfile** on the property that takes it: The **Dungeon...** and **World...** dialogs make one for you from their Style.

**Use it in your game:** Start from a preset in code (`MDSStyleProfile.flowing()`, `interlocked()`, `screens()` or `hybrid()`), change the numbers and hand it to `MDSDungeonGenerator`. Most people only pick a style in the dialogs.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `style_name` | String | `"custom"` | _(not documented)_ |
| **Rooms** | | | |
| `rooms_min` | int | `10` | How many rooms an area has, at least and at most. |
| `rooms_max` | int | `16` | _(not documented)_ |
| `room_min_screens` | Vector2 | `Vector2(1, 1)` | A room's size in screens, smallest and largest (x across, y down). |
| `room_max_screens` | Vector2 | `Vector2(2, 2)` | _(not documented)_ |
| `shafts` | float (range) | `0.12` | Share of tall, narrow rooms (vertical shafts). |
| `screen_rooms` | bool | `false` | Rooms are rectangles of whole screens, one or a row or a column of them, with doors lined up with the screen grid (see `MDSAreaGenerator.partition_screens`, `MDSAreaTools.add_screen_door`). |
| `passages` | bool | `false` | With `screen_rooms` and a "screens" interior: rooms are cut as passages through solid rock (see `MDSScreenRooms.passage`), each shaped by the abilities its doors need. Every room of the area, its boss arena too, is drawn in `passage_back` and `passage_rock`. |
| `climb_planks` | bool | `false` | With a "hybrid" interior: its rooms are crossed without cling grip, one screen tall with their blocks hanging from the ceiling, walked and jumped through from door to door (the starter area that hands out cling grip before a Hybrid area, see `hybrid_starter`). A plank goes in only where a room can't be crossed without one. |
| `one_row` | bool | `false` | Lay the area's rooms out in one row, side by side, so its doors are in their walls at floor height (the starter area, whose rooms are walked through with no climbing). |
| `passage_back` |  | `MDSScreenRooms.BACK_COLOR` | A passage's color behind it, and of its rock deep in. |
| `passage_rock` |  | `MDSScreenRooms.ROCK_COLOR` | _(not documented)_ |
| `area_shape` | MDSAreaGenerator.Shape | `MDSAreaGenerator.Shape.HYBRID` | The area's outline (see `MDSAreaGenerator.Shape`). |
| **Layout** | | | |
| `loops_min` | int | `1` | Extra loops beyond the main route, at least and at most. |
| `loops_max` | int | `2` | _(not documented)_ |
| `routes` | int | `1` | Parallel routes: 1 is one main route; more add routes that leave the main one and join it again further on. |
| `shortcuts_min` | int | `0` | Shortcuts: one-way doors from deep in the area back to a save or hub, opened from the far side. |
| `shortcuts_max` | int | `1` | _(not documented)_ |
| `dead_end_share` | float (range) | `0.1` | Share of rooms that are dead ends, at most. |
| `optional_share` | float (range) | `0.2` | Share of rooms off the main route (optional), roughly. |
| **Gates** | | | |
| `locks` | int | `2` | Locks on the main route (each needs something found before it). |
| `ability_share` | float (range) | `0.85` | Share of locks that need an ability (the rest need a key or a lever). |
| `key_distance_early` | Vector2i | `Vector2i(0, 2)` | How far a key sits from its lock, in rooms, near the start of the area and later on. |
| `key_distance_late` | Vector2i | `Vector2i(0, 2)` | _(not documented)_ |
| **Pacing** | | | |
| `save_every` | int | `0` | A save room every this many rooms along the main route (0: only before hard runs). |
| `save_before_locks` | bool | `true` | A save room before each lock (a hard run follows it). |
| `boss_save_within` | int | `2` | A save room at most this many rooms before the boss. |
| `boss` | bool | `true` | The area ends with a boss room. |
| `escape_run` | bool | `false` | The last stretch is an escape run: no saves, no side rooms, one way out. |
| `escape_rooms` | int | `3` | The rooms of the escape run. |
| **Interiors** | | | |
| `interior_path` | String | `"outdoor"` | The cave styles room interiors use (see `MDSCaveShapes`): path rooms, hubs, boss rooms. |
| `interior_hub` | String | `"outdoor"` | _(not documented)_ |
| `interior_boss` | String | `"arena"` | _(not documented)_ |
| `flow_screens` | float | `0.0` | A run of open ground at least this many screens long (0: no check), for flowing movement. |
| **Tiles** | | | |
| `room_tileset` | String | `""` | The tileset the area's new room scenes paint with (empty: the world's Room tileset). |
| `looks` | Array | `[]` | The looks the area's rooms are painted in, one picked for each room (rooms joined by a door get different ones where there are enough): [{set, terrain, weight, name}] (a terrain of `room_tileset`; weight: how often it is picked, 1 to 5). Empty: the terrain Generate is given. See `MDSRoomLooks`. |
| `accent` | Dictionary | `{}` | A terrain ({set, terrain, name}) painted on a share (`accent_share`) of each room's blocks, so the rock isn't all one look. Empty: none. |
| `accent_share` | float (range) | `0.25` | _(not documented)_ |
| `frame` | Dictionary | `{}` | A terrain ({set, terrain, name}) for each room's walls, ceiling and floor, the same in every room of the area. Empty: the room's own look. |
| `back` | Dictionary | `{}` | A terrain ({set, terrain, name}) for the back wall behind each room's rock and in its shafts, kept darker than the rock. Empty: the tileset's foliage, as before. |
| `solid_tiles` | bool | `true` | On: the tiles of the looks, the accent and the frame are solid. Any of them `room_tileset` gives no collision shape gets a full-tile one when room scenes are made (see `MDSRoomLooks.make_solid`). Off: they collide as the tileset says. |

## 7. NPCs, dialogue, shops and equipment

Characters to talk to, conversations, buying and charms.

### 119. `MDSNPC`

**Is a:** `MDSNPC` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/npc/mds_npc.gd`

A character to talk to. Standing at it shows `prompt` over it (like an `MDSGate`'s); pressing `interact` starts its conversation (`talk`) in the game's `MDSDialogueBox` (the node in group `mds_dialogue_box`).

`alt_dialogues` ({condition, dialogue}) replace `dialogue` as the story moves on: the first whose MDS condition string (`boss:Warden`, `flag:met_elder`, `item:red_key`, an ability) is met wins. Lines are skipped while their own condition is unmet and set their flag when shown; with no dialogue box in the game the flags are set at once. NPCs that move with the story can check a flag when their room loads, or use MDS's `carry_over` group.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSNPC`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A character to talk to: standing at it shows `prompt`, Up starts `dialogue` in the game's dialogue box. `alt_dialogues` switch the conversation on conditions (a flag, an item).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `npc_name` | String | `""` | Its name, shown with its lines. |
| `dialogue` | MDSDialogueData |  | What it says (`MDSDialogueData`). |
| `alt_dialogues` | Array[Dictionary] | `[]` | {"condition": String, "dialogue": MDSDialogueData}, the first met wins. |
| `prompt` | String | `"Talk"` | Shown over it while the player can talk ({name}: `npc_name`). |
| `size` |  | `Vector2(36, 64)` | _(not documented)_ |
| `body_color` |  | `Color(0.55, 0.62, 0.78)` | _(not documented)_ |
| `face_player` | bool | `true` | Turns toward the player standing at it. |

**Signals** (Node dock > Signals, to connect): `talked(dialogue: MDSDialogueData)`, `conversation_ended`

### 120. `MDSDialogueTrigger`

**Is a:** `MDSDialogueTrigger` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/world/mds_dialogue_trigger.gd`

A conversation with anything: put it on (or beside) a door, a chest, a statue, a sign, a lever, a sleeping boss, and the player talks to that. Standing in it shows `prompt` and pressing `interact` starts `dialogue` in the game's `MDSDialogueBox` (INTERACT), or the conversation starts as the player walks in (TOUCH).

`alt_dialogues` ({condition, dialogue}) replace `dialogue` as the story moves on: the first whose MDS condition string is met wins. While `condition` is unmet it stays silent. With `once` it has its say the first time only (kept like a collected item, also after a save and load). The other side of the conversation is `speaker_name`, else its parent's name in conversations (`get_dialogue_name()`: an NPC's, a boss's), else the parent node's name. Its area of `size` stands on its origin. Without a dialogue box in the game, the lines' flags are set at once.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSDialogueTrigger`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Lets the player talk to anything: a door, a chest, a statue, a sign. Give it a collision shape and `dialogue`; INTERACT waits for Up, TOUCH starts when the player walks in.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `dialogue` | MDSDialogueData |  | The conversation started. |
| `alt_dialogues` | Array[Dictionary] | `[]` | {"condition": String, "dialogue": MDSDialogueData}, the first met wins. |
| `trigger` | Trigger | `Trigger.INTERACT` | INTERACT (press Up in it) or TOUCH (walk into it). |
| `speaker_name` | String | `""` | Who speaks (empty: its parent's name, see the class description). |
| `prompt` | String | `"Look"` | Shown over it while the player can talk (INTERACT). |
| `once` | bool | `false` | Only the first time (kept in the save). |
| `condition` | String | `""` | Silent while this MDS condition string is unmet (empty: always talks). |
| `size` |  | `Vector2(64, 96)` | Its area, standing on its origin. |

**Signals** (Node dock > Signals, to connect): `started(dialogue: MDSDialogueData)`, `ended`

### 121. `MDSDialogueData`

**Is a:** `MDSDialogueData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_dialogue_data.gd`

A conversation: its lines in order (`MDSDialogueLine`), shown by `MDSDialogueBox`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSDialogueData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSDialogueData**).

**Use it in your game:** A conversation: a list of `MDSDialogueLine`s, optionally with its own text reveal (letter by letter, word by word).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | _(not documented)_ |
| `lines` | Array[MDSDialogueLine] | `[]` | The conversation's lines (`MDSDialogueLine`). |
| `reveal` | MDSTextReveal |  | How its lines come onto the screen (a line's own `MDSDialogueLine.reveal` wins). Empty: the dialogue box's. |

### 122. `MDSDialogueLine`

**Is a:** `MDSDialogueLine` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_dialogue_line.gd`

One line of a conversation (`MDSDialogueData`). It is skipped while `condition` (an MDS condition string: `dash`, `item:red_key`, `flag:met_elder`, `boss:Warden`...) is unmet. Showing it sets `set_flag` and starts `start_quest`. `choices` ({text, next: line index or -1 to end, set_flag}) let the player answer.

A line `from_player` is the player's side of the conversation: the dialogue box names it after the player (`MDSDialogueBox.player_name`) and shows its portrait on the right.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSDialogueLine` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSDialogueLine**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `speaker` | String | `""` | Who says it. |
| `text` | String (multiline) | `""` | What is said. |
| `portrait` | Texture2D |  | _(not documented)_ |
| `voice` | AudioStream |  | The line spoken: a recording that plays as the line comes up, in place of the letters' typing sound. It ends early when the player goes on to the next line. |
| `from_player` | bool | `false` | The player says it (named and pictured on the right), not the one talked to. |
| `reveal` | MDSTextReveal |  | How it comes onto the screen (`MDSTextRevealLetters`, `MDSTextRevealWords`...). Empty: the conversation's, else the dialogue box's. |
| `condition` | String | `""` | Shown only when this condition is met (`flag:x`, `item:y`...). |
| `set_flag` | String | `""` | A story flag set when the line is shown. |
| `start_quest` | MDSQuestData |  | A quest showing it starts (learnt by the game if new). |
| `choices` | Array[Dictionary] | `[]` | Answers the player picks from. |

### 123. `MDSCutscene`

**Is a:** `MDSCutscene` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_cutscene.gd`

A cutscene: its steps in order (`MDSCutsceneStep`), played by `MDSCutscenePlayer` (put one in the room, or let an `MDSCutsceneTrigger` start it). The player can skip it while `skippable`: what it leaves behind (flags, where actors stand, the fade, the music) stays as if it had played out.

`problems(room)` lists what is wrong, one line per step: a dialogue step with no dialogue, a branch to a label no step has, a node path not in the room. The inspector of a cutscene player or trigger shows them under its Preview button.

**Add it in Godot:** FileSystem dock > right-click > **New Resource** > `MDSCutscene`, or on a cutscene trigger's `cutscene` field > **New MDSCutscene**. The MCP tool `mds_cutscene_create` makes one from a list of steps.

**Use it in your game:** An intro, a boss's entrance, a door opening across the room, a conversation that walks the player somewhere. Add steps in order; the inspector shows each step's own fields.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | Its name, in logs and the trigger's box in the editor. |
| `steps` | Array[MDSCutsceneStep] | `[]` | What happens, in order. |
| `skippable` | bool | `true` | Whether the player can skip it (Start or Esc). |

### 124. `MDSCutsceneStep`

**Is a:** `MDSCutsceneStep` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_cutscene_step.gd`

One step of a cutscene (`MDSCutscene`). `kind` says what it does, and the inspector shows only the fields that kind uses:

- LOCK_PLAYER, UNLOCK_PLAYER: holds the player still (input off, gravity on) and gives them back.
- CAMERA_FOCUS: holds the camera on `target` at `zoom` times the room's zoom, for `seconds` (0: until CAMERA_RELEASE or the end). CAMERA_FRAME shows all of `area` (room coordinates). CAMERA_RELEASE gives the camera back.
- MOVE_ACTOR: moves `target` to `to_node` (a marker), else to `to` (room coordinates), at `speed` or in `seconds`. The player walks there along the floor; anything else glides.
- DIALOGUE: plays `dialogue` in the dialogue box, `speaker` talking.
- WAIT, SET_FLAG (`!flag` clears it), BRANCH (jumps to the step labelled `goto` while `condition` is met).
- ANIMATION: plays `animation` on `target` (an AnimationPlayer in it, an AnimatedSprite2D, or anything with `play_animation`). SOUND: sound event `sound_event` at `target`. MUSIC: changes to `music` (empty: back to the area's). FADE: fades the screen to `fade_alpha` of `fade_color` over `seconds`.
- VIDEO: plays `video`, an Ogg Theora film (`.ogv`, the format Godot plays; convert an .mp4 first), over the whole screen, with black bars where its shape differs. With `pause_game` (on) the game, its sounds and its music hold still meanwhile. A skip cuts it short. So a film plays from anything that starts a cutscene: an `MDSCutsceneTrigger` the player touches or uses in a room, a room starting (`autoplay`), or code.
- ROOM: moves the player to `room`, into its `gate` or standing at `to` (room coordinates, their feet), at once: put a FADE before and after it. The steps after it play there.
- ABILITY: gives the player `ability` (an `MDSAbilityData`), as an `MDSAbilityPickup` does, with its popup.

Node fields are paths from the room; an empty `target` is the player. With `wait` off the next step starts at once while this one goes on, so moves, camera, fades and dialogue can run side by side.

**Add it in Godot:** Inside an `MDSCutscene`'s `steps` list: **Add Element** > **New MDSCutsceneStep**, then pick its `kind`.

**Use it in your game:** Build the cutscene step by step. `describe()` gives a one-line summary of a step for logs and tools.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `kind` | Kind | `Kind.WAIT` | What it does; the other fields shown follow it. |
| `label` | String | `""` | A name a BRANCH can jump to. |
| `wait` | bool | `true` | Whether the cutscene waits for it before the next step. |
| `target` | NodePath |  | The node it acts on, from the room (empty: the player). |
| `seconds` | float | `1.0` | How long: a wait, a fade, a camera hold, a move. |
| `zoom` | float | `1.5` | CAMERA_FOCUS: times the room camera's zoom. |
| `area` | Rect2 | `Rect2(0, 0, 640, 360)` | CAMERA_FRAME: what to show, in room coordinates. |
| `ability` | MDSAbilityData |  | ABILITY: the ability to give. |
| `to / to_node` | Vector2 / NodePath |  | MOVE_ACTOR: where to, a point or a marker. |
| `speed` | float | `0.0` | MOVE_ACTOR: px/s (0: the player's run speed, or 160). |
| `dialogue / speaker` | MDSDialogueData / NodePath |  | DIALOGUE: the conversation and who talks. |
| `flag` | String | `""` | SET_FLAG: the flag (`!flag` clears it). |
| `condition / goto` | String |  | BRANCH: an MDS condition string and the label to jump to. |
| `animation` | StringName |  | ANIMATION: its name. |
| `sound_event` | StringName |  | SOUND: the sound bank's event. |
| `music` | AudioStream |  | MUSIC: the new music (empty: the area's). |
| `fade_color / fade_alpha` | Color / float | `Color.BLACK` / `1.0` | FADE: to what. |
| `video` | VideoStream |  | VIDEO: the film, an `.ogv` file. |
| `video_volume_db` | float (range) | `0.0` | VIDEO: how loud its sound is. |
| `pause_game` | bool | `true` | VIDEO: holds the game still while it plays. |
| `room` | String | `""` | ROOM: the room to go to, by its name in the world. |
| `gate` | String | `""` | ROOM: the gate to come in by (empty: at `to`). |

### 125. `MDSCutscenePlayer`

**Is a:** `MDSCutscenePlayer` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/cutscene/mds_cutscene_player.gd`

Plays a `MDSCutscene`: its steps one after another (side by side where a step doesn't `wait`). Put it in a room with `autoplay`, call `play()` from code (it returns when the cutscene ends), or let an `MDSCutsceneTrigger` start it.

While it plays, a skippable cutscene ends at once when the player presses one of `skip_actions` (outside a conversation): `skip()` runs the rest of the steps instantly, so flags are set, actors stand where they would, the music and the fade are as the cutscene leaves them, then the camera and the player are given back. Lines of a skipped conversation set their flags when their condition is met, choices aside. The player is always unlocked at the end, and the camera released, whatever the steps did.

Its inspector has a **Preview cutscene** button: it plays the room from here, as "Play from here" does, and runs the cutscene as soon as the room is in.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCutscenePlayer`.

**Use it in your game:** A cutscene that plays as the room starts (`autoplay`), or one your code starts: `await $CutscenePlayer.play()`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `cutscene` | MDSCutscene |  | What it plays. |
| `autoplay` | bool | `false` | Plays as the room starts. |
| `skip_actions` | Array[StringName] | `[&"pause"]` | The input actions that skip it. |

**Signals** (Node dock > Signals, to connect): `started(cutscene: MDSCutscene)`, `finished(cutscene: MDSCutscene, skipped: bool)`

### 126. `MDSCutsceneTrigger`

**Is a:** `MDSCutsceneTrigger` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/cutscene/mds_cutscene_trigger.gd`

Starts `cutscene` when the player walks in (TOUCH) or presses `interact` while standing in it (INTERACT, showing `prompt`). With `once` it plays the first time only (kept like a collected item, also after a save and load). While `condition` (an MDS condition string) is unmet it does nothing. It plays through its own `MDSCutscenePlayer` child, made when the game runs if it has none. Its area of `size` stands on its origin.

Its inspector has the same **Preview cutscene** button as the cutscene player; the player starts just beside it.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSCutsceneTrigger`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** Put it where the scene should happen: a boss's doorway, the first step into a new area, a statue to look at (INTERACT).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `cutscene` | MDSCutscene |  | What it plays. |
| `trigger` | Trigger | `Trigger.TOUCH` | TOUCH (walk in) or INTERACT (press Up in it). |
| `prompt` | String | `"Look"` | Shown over it while the player can start it (INTERACT). |
| `once` | bool | `true` | Only the first time (kept in the save). |
| `condition` | String | `""` | Does nothing while this MDS condition string is unmet. |
| `size` | Vector2 | `Vector2(96, 128)` | Its area, standing on its origin. |

**Signals** (Node dock > Signals, to connect): `triggered(cutscene: MDSCutscene)`

### 127. `MDSQuestData`

**Is a:** `MDSQuestData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_quest_data.gd`

A quest: a title, a description and steps (`MDSQuestStep`) done one after another. `MDSGameplay` keeps where each quest stands and saves it. It starts with `MDSGameplay.start_quest`, a dialogue line's `start_quest`, or by itself once `start_when` is met. Each step is done when its `done_when` condition is met (an item, a boss, a flag, an ability...) or when game code calls `MDSGameplay.complete_quest_step`. When the last is done it gives its rewards: items, money and flags.

A `hidden` quest stays out of the Journal's quest log until it starts; others show as "not started" once the game knows them (`MDSGameplay.quests_database`). A door or an area objective can wait for a quest with the condition `quest:<id>`. The Progress tab lists every quest's steps with the sphere each can first be done in, and the Issues tab names a step that can never complete.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSQuestData` > Save as `.tres`. Add steps in its `steps` list (**New MDSQuestStep**). Then add it to the Gameplay node's `quests_database`, or to a dialogue line's `start_quest`.

**Use it in your game:** A side errand from an NPC: "Find two herbs" (`item:herb>=2`), "Defeat the Warden" (`boss:Warden`), "Tell the keeper" (completed by code), with a potion and 50 coins as the reward.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `id` | String | `""` | Its id in the save and in `quest:<id>`. Empty: its file's name. |
| `title` | String | `""` | Its name, as the player reads it. |
| `description` | String | `""` | What it is about, shown in the Journal. |
| `steps` | Array[MDSQuestStep] | `[]` | Its steps, done one after another. |
| `start_when` | String | `""` | Starts by itself once this MDS condition string is met (empty: something must start it). |
| `hidden` | bool | `true` | Out of the quest log until it starts. |
| `reward_items` | Dictionary | `{}` | Item id -> how many, given when it is done. |
| `reward_flags` | PackedStringArray | `[]` | Flags set when it is done (a `!flag` clears one). |
| `reward_currency` | int | `0` | Money given when it is done. |

### 128. `MDSQuestStep`

**Is a:** `MDSQuestStep` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_quest_step.gd`

One step of an `MDSQuestData`. It is done when `done_when` (an MDS condition string) is met, or, when that is empty, when game code calls `MDSGameplay.complete_quest_step`. While it is the step to do, the map shows a quest marker in `marker_room` (if set), titled `marker_title` or the quest's title, and the objective banner shows its text.

**Add it in Godot:** In an `MDSQuestData`'s `steps` list: **Add Element** > **New MDSQuestStep**.

**Use it in your game:** "Bring the lantern to the lighthouse", done when `flag:lantern_lit`, with its marker on the lighthouse room.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `text` | String | `""` | What to do, as the player reads it (Journal, banner, map marker). |
| `done_when` | String | `""` | The MDS condition string that completes it (empty: game code does). |
| `marker_room` | String | `""` | The room id its map marker goes on while it is the step to do. |
| `marker_title` | String | `""` | The marker's title (empty: the quest's title). |

### 129. `MDSShop`

**Is a:** `MDSShop` → `MDSNPC` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/npc/mds_shop.gd`

A shopkeeper: talking to it says its `dialogue` (a greeting, if any), then opens the game's shop screen (the node in group `mds_shop_screen`, an `MDSShopScreen`) on its `inventory`. Each entry has a price (0: the item's `MDSItemData.value`), a stock (-1: endless) kept in the save (`ext.gameplay.shops`) and a condition (an MDS condition string) that hides it while unmet.

Bought items are added to the inventory (`MDSGameplay.add_item`); an UPGRADE with an effect (more health, more mana) applies it at once.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSShop`. Also on the Room view's **Effects > Gameplay Objects** menu.

**Use it in your game:** A shopkeeper NPC: set `inventory` (an `MDSShopInventory` of items, prices and stock). Talking opens the shop screen.

**Inspector properties** (plus those of `MDSNPC`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `inventory` | MDSShopInventory |  | What it sells (`MDSShopInventory`). |
| `shop_id` | String | `""` | Its key in the save. Empty: its object id (room/path). |

**Signals** (Node dock > Signals, to connect): `bought(item: MDSItemData, price: int)`, `shop_opened`, `shop_closed`

### 130. `MDSShopInventory`

**Is a:** `MDSShopInventory` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_shop_inventory.gd`

What a shop (`MDSShop`) sells: each entry {item: MDSItemData, price (0: the item's value), stock (-1: endless), condition (an MDS condition string; empty: always)}. The stock left is kept in the save.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSShopInventory` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSShopInventory**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `entries` | Array[Dictionary] | `[]` | _(not documented)_ |

### 131. `MDSEquipmentData`

**Is a:** `MDSEquipmentData` → `MDSItemData` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_equipment_data.gd`

A charm: equipped while resting on a bench (`MDSGameplay.equip`), it costs `slot_cost` of the player's `MDSGameplay.equip_slots`, changes stats while equipped (`stat_mods`: `max_health`, `max_mana`, `defense`, `damage`, or any `MDSMovementConfig` field, added) and lends abilities (`grants`) that are not kept when it is taken off.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSEquipmentData` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSEquipmentData**).

**Use it in your game:** A charm: its `slot_cost`, stat changes (`stat_mods`: damage, max_health, max_run_speed...) and abilities it lends while worn (`grants`).

**Inspector properties** (plus those of `MDSItemData`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `slot_cost` | int | `1` | Equipment slots it takes. |
| `stat_mods` | Dictionary | `{}` | Stat -> amount added while equipped ({"max_run_speed": 40, "damage": 1}). |
| `grants` | PackedStringArray | `[]` | Abilities active while equipped (not written to `MDSWorldGame.abilities`). |

### 132. `MDSItemEffect`

**Is a:** `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_item_effect.gd`

What using an item does (`MDSGameplay.use_item`): override `apply`. The built-ins are `MDSHealEffect`, `MDSMaxHealthEffect`, `MDSManaEffect` and `MDSBuffEffect`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSItemEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSItemEffect**).

**Inspector properties**:

_No Inspector properties of its own._

### 133. `MDSHealEffect`

**Is a:** `MDSHealEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_heal_effect.gd`

Restores `amount` health (`MDSHealth.heal`).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSHealEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSHealEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `amount` | int | `1` | _(not documented)_ |

### 134. `MDSCureEffect`

**Is a:** `MDSCureEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_cure_effect.gd`

Clears statuses (`MDSStatusEffect`) from the one using the item: those of `ids`, or all of them when it is empty (`MDSHealth.clear_statuses`). An antidote clears poison. An item with only a cure is not used up when there is nothing to clear.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSCureEffect` > Save as `.tres`. Then drag the file onto an item's effects (or click that property > **New MDSCureEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `ids` | PackedStringArray | `[]` | The status ids it clears (empty: every one). |

### 135. `MDSMaxHealthEffect`

**Is a:** `MDSMaxHealthEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_max_health_effect.gd`

Raises maximum health by `amount` (kept in the save, see `MDSGameplay.max_health`) and fills it.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSMaxHealthEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSMaxHealthEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `amount` | int | `1` | _(not documented)_ |

### 136. `MDSManaEffect`

**Is a:** `MDSManaEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_mana_effect.gd`

Restores `amount` mana, and raises maximum mana by `max_up`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSManaEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSManaEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `amount` | int | `33` | _(not documented)_ |
| `max_up` | int | `0` | _(not documented)_ |

### 137. `MDSBuffEffect`

**Is a:** `MDSBuffEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_buff_effect.gd`

For `duration` seconds, adds `amount` to a stat of the player: `damage`, `defense`, or a field of its `MDSMovementConfig` (`max_run_speed`...). See `MDSPlayer.add_buff`.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSBuffEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSBuffEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `stat` | String | `"damage"` | _(not documented)_ |
| `amount` | float | `1.0` | _(not documented)_ |
| `duration` | float | `30.0` | _(not documented)_ |

### 138. `MDSMapEffect`

**Is a:** `MDSMapEffect` → `MDSItemEffect` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_map_effect.gd`

Shows the map of `area` (`MDSWorldGame.map_area`): put it on an upgrade item an `MDSShop` sells (Hollow Knight's Cornifer), or on an item used from the inventory. Empty `area`: the area the player is in. Does nothing (and isn't used up) when that map is already known.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSMapEffect` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSMapEffect**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `area` |  | `""` | The area whose map it shows (as named on the world map). Empty: the area the player is in. |

### 139. `MDSLevelCurve`

**Is a:** `MDSLevelCurve` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_level_curve.gd`

Experience levels, with the LEVELS progression setting: reaching level n takes `base_xp * growth^(n - 2)` more XP than level n - 1, and each level past the first gives `health_per_level` health and `damage_per_level` damage.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSLevelCurve` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSLevelCurve**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `base_xp` | int | `20` | _(not documented)_ |
| `growth` | float | `1.5` | _(not documented)_ |
| `max_level` | int | `30` | _(not documented)_ |
| `health_per_level` | int | `1` | _(not documented)_ |
| `damage_per_level` | float | `0.0` | _(not documented)_ |

### 140. `MDSTextReveal`

**Is a:** `MDSTextReveal` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_text_reveal.gd`

How a line of dialogue comes onto the screen in an `MDSDialogueBox`. This one shows the whole line at once; `MDSTextRevealLetters` types it letter by letter and `MDSTextRevealWords` word by word. Set one on the dialogue box (every line), on an `MDSDialogueData` (a conversation: a boss speaking word by word) or on an `MDSDialogueLine` (one line).

Another style is a script extending this one that overrides `visible_characters`: The player's `MDSOptions.text_speed` speeds every style up or down (Instant shows lines whole), and pressing an advance action shows the rest of the line.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSTextReveal` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSTextReveal**).

**Inspector properties**:

_No Inspector properties of its own._

### 141. `MDSTextRevealLetters`

**Is a:** `MDSTextRevealLetters` → `MDSTextReveal` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_text_reveal_letters.gd`

Types the line out letter by letter (a typewriter), with a beat after punctuation.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSTextRevealLetters` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSTextRevealLetters**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `letters_per_second` | float (range) | `45.0` | Letters shown per second. |
| `pause_after_stop` | float (range) | `0.25` | Seconds the typing waits after . ! ? and … |
| `pause_after_comma` | float (range) | `0.08` | Seconds it waits after , ; : and dashes. |

### 142. `MDSTextRevealWords`

**Is a:** `MDSTextRevealWords` → `MDSTextReveal` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_text_reveal_words.gd`

Shows the line a word at a time, with a beat after the words that end in punctuation. A word comes with the spaces after it.

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSTextRevealWords` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSTextRevealWords**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `words_per_second` | float (range) | `6.0` | Words shown per second. |
| `pause_after_stop` | float (range) | `0.3` | Seconds it waits after a word ending in . ! ? or … |
| `pause_after_comma` | float (range) | `0.1` | Seconds it waits after a word ending in , ; : or a dash. |

## 8. Game UI (the Gameplay Kit's screens)

Create game scene with *Include gameplay kit* adds these under the game's UI CanvasLayer. You mostly restyle them.

### 143. `MDSHud`

**Is a:** `MDSHud` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_hud.gd`

The heads-up display, in the game's UI layer: the player's health as marks, one a point, or as a bar (`health_look`), its mana as a bar, its currency (and level, with LEVELS progression) top left, and the boss's name and health at the bottom while a boss fight is on (`MDSGameplay.boss_started` to `MDSGameplay.boss_ended`). MDS's minimap stays where Create game scene put it. It reads the game through `MDSGameplayUi.game_for`; delete it to use your own.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSHud`.

**Use it in your game:** Health marks or a health bar, mana bar, currency, a boss health bar during fights. Restyle with its colours and sizes, or pick a menu theme for the world: the HUD wears it too. For a health bar set `health_look` to Bar and `MDSGameplay.health_unit` to 20 or so.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `health_look` | HealthLook | `MARKS` | Marks: one for each point. Bar: one long bar that drains and fills (`MDSHealthBar`). |
| `mask_size` | float | `26.0` | _(not documented)_ |
| `mask_gap` | float | `6.0` | _(not documented)_ |
| `full_color` |  | `Color(0.95, 0.93, 0.88)` | _(not documented)_ |
| `empty_color` |  | `Color(0.25, 0.24, 0.28, 0.8)` | _(not documented)_ |
| `mana_color` |  | `Color(0.55, 0.7, 1.0)` | _(not documented)_ |
| `mana_px` | float | `1.6` | Mana bar width per point of mana. |
| `margin` |  | `Vector2(24, 20)` | _(not documented)_ |
| `boss_bar_size` |  | `Vector2(560, 14)` | _(not documented)_ |
| `show_statuses` | bool | `true` | Show the player's statuses (`MDSStatusEffect`) under the mana bar, each with its time left. |
| `status_icon_size` | float | `22.0` | _(not documented)_ |
| `bar_px` | float | `54.0` | Length of the health bar for each point of maximum health, so an upgrade makes it longer. |
| `bar_height` | float | `16.0` | _(not documented)_ |
| `bar_max_length` | float | `620.0` | It grows no longer than this. |
| `low_health` | float | `0.3` | At this share of health and under it the bar changes color and beats (0: never). |
| `bar_marks` | bool | `true` | A small mark at each point along the bar's lower edge. |

### 144. `MDSToast`

**Is a:** `MDSToast` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_toast.gd`

Short notices at the top of the screen, one after another: what the kit announces (`MDSGameplay.notice`: an item picked up, "Requires Dash" when a gate won't let the player through, a level), and "Map updated" when a bench saves rooms visited since the last save. `show_text` adds one of your own.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSToast`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `show_time` | float | `2.2` | Seconds each notice stays. |
| `fade_time` | float | `0.25` | _(not documented)_ |
| `max_queue` | int | `6` | Notices waiting beyond this are dropped (the oldest first). |
| `map_updated_text` | String | `"Map updated"` | _(not documented)_ |

### 145. `MDSAbilityPopup`

**Is a:** `MDSAbilityPopup` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_ability_popup.gd`

Shown when the player gains an ability (`MDSGameplay` calls `show_ability`): its icon, its name, what it does and the key or button of its input action. The game pauses until it is closed (jump, attack, interact or accept, after `min_time`). Put it under the game's UI CanvasLayer (Create game scene does); delete it for no popups.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSAbilityPopup`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `pause_game` | bool | `true` | Pause the game while it shows. |
| `confirm_actions` | PackedStringArray | `["ui_accept", "jump", "attack", "interact"]` | _(not documented)_ |
| `min_time` | float | `0.6` | Seconds before it can be closed (so a held button doesn't skip it). |
| `gamepad_glyphs` | bool | `false` | Always show the gamepad button rather than the key. Off: the options' input glyphs choose (`MDSOptions.use_gamepad_glyphs`: keyboard, gamepad, or the gamepad when one is connected). |

**Signals** (Node dock > Signals, to connect): `closed`

### 146. `MDSPauseMenu`

**Is a:** `MDSPauseMenu` → `MDSGameplayScreen` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_pause_menu.gd`

The pause menu: `pause` (Esc, Start) opens it and closes it, `map` (Tab, Back) opens it on the map. Its tabs, switched with `menu_prev` and `menu_next` (Q / E, LB / RB): Map (a full-screen `MDSWorldMapView` of what was explored, `MDSWorldMapView.follow_player` off), Inventory (`MDSInventoryScreen`), Equipment (`MDSEquipmentScreen`), Journal (the quest log, `MDSGameplay.get_quest_log`, then lore tablets read: flags `journal_<id>`), Bestiary (enemies defeated), Options (`MDSOptionsMenu`) and Quit. The game is paused while it is open. It opens only while nothing else holds the game (no other screen, not between rooms).

On the map the player writes pins of their own (`pin_editor`, an `MDSMapPinEditor`: a title, a short description, a kind): a click on the map opens it for a pin there, Pin where I am (a gamepad's way) for one where the player stands, and a click on one of their own pins to change it or Remove it. Markers the game put (a boss room, a quest's target) only show. The map zooms and moves (`MDSWorldMapView.zoomable`): the wheel or RT / LT zoom (out below the whole map too), a drag or the right stick moves it, and it opens on the player. A marker pointed at (the mouse over it, or in the middle of the map) shows its description.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSPauseMenu`.

**Use it in your game:** Esc/Start opens it; Tab/Back opens it on the Map tab (zoom, pins and markers there). Tabs: Map, Inventory, Equipment, Journal, Bestiary, Options, Quit. Set `quit_scene` to your title scene.

**Inspector properties** (plus those of `MDSGameplayScreen`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `quit_scene` | String (file) | `""` | The scene Quit goes to (a title scene). Empty: the game's `MDSTitleScreen`, else quit the game. |
| `menu_theme` | MDSMenuTheme | `null` | This menu's own look. Null: the one picked for the world (the world setting `menu_theme`, **Scenes > Menu themes (menus, health bar, dialogue)...** in the World panel), else the kit's own look. Players can't change it. |

### 147. `MDSMapPinEditor`

**Is a:** `MDSMapPinEditor` → `PanelContainer` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_map_pin_editor.gd`

A box to write a pin of the player's own on the map: its title, a short description and its kind (`kinds`: a flag, a note, a danger...). `MDSPauseMenu`'s map opens it on a click on the map, on Pin where I am, and on a click on one of the player's own pins (to change it, or Remove it). OK (or Enter in the title) says `confirmed`, Cancel (or Esc, B) `cancelled`. It works with the keyboard and the gamepad (its fields are in the focus order; on a phone the screen keyboard opens for them).

In a menu of your own: `open_new` or `open_edit`, then put the pin with `MDSWorldGame.add_map_marker` when it is confirmed.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMapPinEditor`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `kinds` | PackedStringArray | `["pin", "note", "danger", "treasure", "key", "quest"]` | The kinds the player picks from (see `MDSWorldMapView.marker_kinds`). |
| `title_length` | int | `40` | The longest title. |

**Signals** (Node dock > Signals, to connect): `confirmed(title: String, description: String, kind: String)`, `removed`, `cancelled`

### 148. `MDSDialogueBox`

**Is a:** `MDSDialogueBox` → `MDSGameplayScreen` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_dialogue_box.gd`

Shows a conversation (`MDSDialogueData`) at the bottom of the screen: the speaker's name and portrait, the text coming in, and the line's choices as buttons. How the text comes is a `MDSTextReveal`: letter by letter (`MDSTextRevealLetters`), word by word (`MDSTextRevealWords`), at once (`MDSTextReveal`) or a style of your own, set here for every line (`reveal`), on a conversation or on a line; the player's Text speed option (`MDSOptions.text_speed`) scales it. `advance_actions` show the rest of the line, then go to the next one. Lines whose condition is unmet are skipped; a line shown sets its flag, a choice picked sets its own and goes to its `next` line (-1: the end).

The other side of the conversation is whoever started it: an `MDSNPC` or `MDSShop`, an `MDSBoss` (its intro and its defeat), an `MDSLoreTablet`, an `MDSDialogueTrigger` on any object, named by its `get_dialogue_name()`. Lines `MDSDialogueLine.from_player` are the player's, named `player_name` with `player_portrait` on the right. They find it in group `mds_dialogue_box`. The game is paused while it is open.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSDialogueBox`.

**Inspector properties** (plus those of `MDSGameplayScreen`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `reveal` | MDSTextReveal |  | How lines come onto the screen when neither the line nor its conversation says. Empty: letter by letter at `chars_per_second`. |
| `chars_per_second` | float | `45.0` | Letters typed per second when `reveal` is empty (0: the whole line at once). |
| `use_text_speed_option` | bool | `true` | The player's Text speed option (`MDSOptions.text_speed`) scales every line's pace. |
| `advance_actions` | PackedStringArray | `["ui_accept", "interact", "jump", "attack"]` | _(not documented)_ |
| `box_height` | float | `190.0` | _(not documented)_ |
| **Player** | | | |
| `player_name` | String | `"You"` | The name over the player's lines (`MDSDialogueLine.from_player`). |
| `player_portrait` | Texture2D |  | The portrait beside the player's lines, on the right (a line's own portrait wins). |
| **Voice** | | | |
| `voice_bus` | StringName | `&"Voice"` | The audio bus spoken lines play on. In a project without it they play on SFX (else Master); add a bus of this name to the project's bus layout and the options list its volume with the others. |
| `voice_volume_db` | float | `0.0` | How loud spoken lines are (dB). |

**Signals** (Node dock > Signals, to connect): `line_shown(index: int, line: MDSDialogueLine)`, `choice_made(index: int, choice: Dictionary)`, `characters_shown(count: int)`, `finished`

### 149. `MDSShopScreen`

**Is a:** `MDSShopScreen` → `MDSGameplayScreen` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_shop_screen.gd`

The screen an `MDSShop` opens (it finds it in group `mds_shop_screen`): what is on sale with prices and stock, the item's description, the currency carried. Accept buys the focused entry; cancel leaves. The game is paused while it is open.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSShopScreen`.

**Inspector properties** (plus those of `MDSGameplayScreen`):

_No Inspector properties of its own._

### 150. `MDSInventoryScreen`

**Is a:** `MDSInventoryScreen` → `HBoxContainer` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_inventory_screen.gd`

The pause menu's Inventory tab: the items carried by category (keys, consumables, upgrades, collectibles; equipment has its own tab), with the focused item's description. Accept uses a consumable (`MDSGameplay.use_item`).

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSInventoryScreen`.

**Inspector properties**:

_No Inspector properties of its own._

### 151. `MDSEquipmentScreen`

**Is a:** `MDSEquipmentScreen` → `HBoxContainer` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_equipment_screen.gd`

The pause menu's Equipment tab: the charms owned with their slot costs, the ones worn marked, the slots used, and the focused charm's effects. Accept puts a charm on or takes it off; away from a bench (setting `equip_at_bench_only`) it is read-only.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSEquipmentScreen`.

**Inspector properties**:

_No Inspector properties of its own._

### 152. `MDSOptionsMenu`

**Is a:** `MDSOptionsMenu` → `VBoxContainer` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_options_menu.gd`

The options (the pause menu's Options tab, and the title screen's): a volume per audio bus, the window, the language (once the game has a translation), accessibility (game speed 50 to 100%, assist mode, screen shake and flash intensity, camera motion, text size, input glyphs, toggled glide) and the controls, each action rebindable for keyboard and gamepad. Every change applies at once and is kept in `user://mds_options.cfg` (`MDSOptions`). Sliders move with left and right; the other rows change with accept.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSOptionsMenu`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `actions` | PackedStringArray | `[]` | Actions listed for rebinding (empty: the kit's). |

**Signals** (Node dock > Signals, to connect): `changed(option: String)`

### 153. `MDSTitleScreen`

**Is a:** `MDSTitleScreen` → `MDSGameplayScreen` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_title_screen.gd`

The title and save slot selection screen: Continue or New game for 3 slots, via `MDSWorldGame.has_save_game`, `MDSWorldGame.read_save_game`, `MDSWorldGame.load_game` and `MDSWorldGame.new_game`.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSTitleScreen`.

**Inspector properties** (plus those of `MDSGameplayScreen`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `slot_count` | int | `3` | Number of save slots (default 3). |
| `title_text` | String | `""` | Title text displayed on the screen (empty: uses world name). |

**Signals** (Node dock > Signals, to connect): `slot_selected(slot_index: int, is_new: bool)`

### 154. `MDSGameplayScreen`

**Is a:** `MDSGameplayScreen` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_gameplay_screen.gd`

The base of the kit's screens that take over the game (pause menu, dialogue, shop, title): it covers the screen, pauses the game while open (`pause_game`; screens opened over one another unpause it when the last one closes), keeps running while paused, gives the focus to its first control (every screen works with only a gamepad or keyboard) and closes on `close_actions`.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGameplayScreen`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `pause_game` | bool | `true` | Pauses the game while it is open. |
| `close_actions` | PackedStringArray | `["ui_cancel"]` | Actions that close it (empty: only code closes it). |

**Signals** (Node dock > Signals, to connect): `opened`, `closed`

### 155. `MDSAreaTitle`

**Is a:** `MDSAreaTitle` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_area_title.gd`

An area's name, faded in near the top of the screen when the player enters the area (the way Hollow Knight and Silksong title their areas), held, and faded out. Put it in the UI (a CanvasLayer) of an `MDSWorldGame` scene.

The text is the area's `title` in the world file (else its name) and its `subtitle` under it.

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSAreaTitle`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game whose areas are titled. Empty: `MDSWorldGame.instance`. |
| `first_visit_only` | bool | `false` | Only the first time each area is entered. |
| `fade_time` | float | `0.8` | _(not documented)_ |
| `hold_time` | float | `2.5` | _(not documented)_ |
| `title_size` | int | `44` | _(not documented)_ |
| `subtitle_size` | int | `18` | _(not documented)_ |
| `title_color` |  | `Color(0.95, 0.92, 0.84)` | _(not documented)_ |
| `height` | float (range) | `0.14` | Where the title sits, as a share of the screen's height from its top. |

**Signals** (Node dock > Signals, to connect): `shown(area: String)`

### 156. `MDSObjectiveBanner`

**Is a:** `MDSObjectiveBanner` → `Control` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_objective_banner.gd`

A banner with the area's objective (`areas[name].objective` in the world file), shown when the player arrives in an area whose objective isn't done, and again, marked done, when it is completed (`MDSWorldGame.objective_completed`). Put it in the UI (a CanvasLayer) of an `MDSWorldGame` scene.

With `show_quests` it also shows each quest's next step as it starts or moves on, and the quest's title when it is done (`MDSGameplay` quests).

**Add it in Godot:** Under a `CanvasLayer` of the game (Create game scene puts the UI in `UI`): Scene dock > **Add Child Node** (Ctrl+A) > search `MDSObjectiveBanner`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game whose objectives are shown. Empty: `MDSWorldGame.instance`. |
| `every_visit` | bool | `false` | Show it every time an area is entered, done or not (off: only while it isn't done). |
| `heading` | String | `"Objective"` | _(not documented)_ |
| `done_heading` | String | `"Objective complete"` | _(not documented)_ |
| `show_quests` | bool | `true` | Also show quests starting, moving on to a new step and being done. |
| `quest_heading` | String | `"Quest"` | _(not documented)_ |
| `quest_done_heading` | String | `"Quest complete"` | _(not documented)_ |
| `fade_time` | float | `0.5` | _(not documented)_ |
| `hold_time` | float | `4.0` | _(not documented)_ |
| `text_color` |  | `Color(0.95, 0.9, 0.75)` | _(not documented)_ |
| `done_color` |  | `Color(0.65, 1.0, 0.6)` | _(not documented)_ |

## 9. Presentation: character animations, camera moments, music, sound effects and level views

Polish that sits on top of a working game.

### 157. `MDSCharacterAnimations`

**Is a:** `MDSCharacterAnimations` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_character_animations.gd`

The art of a player, an enemy or a boss: spritesheets and an animation for each state and move. Give it to `MDSPlayer.animations` or `MDSEnemy.animations`; a character without one (or whose animations have no frames) keeps its built-in drawing. A state or move without an animation plays the nearest one (`resolve`). "Set up animations..." in the inspector edits it; it can be shared between characters.

**Add it in Godot:** Select the player, an enemy or a boss and press **Set up animations...** above `animations` in the inspector (**Animations...** in the Fight editor).

**Use it in your game:** Your own art for a character: add spritesheets, single pictures or an Aseprite file, pick a state (`run`, `jump`, `attack`...) and drag over its frames. Save it as a `.tres` to share it between enemies of a kind. What is missing plays the nearest animation there is.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `sheets` | Array[MDSSpriteSheet] | `[]` | The pictures the frames come from. |
| `clips` | Array[MDSAnimationClip] | `[]` | _(not documented)_ |
| `frames` | SpriteFrames |  | Animations made in Godot's own SpriteFrames editor. Those named like a state or move are used as they are; a clip can use any of them (`MDSAnimationClip.animation`). |
| `aseprite_files` |  | `PackedStringArray()` | Aseprite exports (their .json) the clips came from, to import them again. |
| **Look** | | | |
| `scale` | Vector2 | `Vector2.ONE` | _(not documented)_ |
| `offset` | Vector2 | `Vector2.ZERO` | Moves the art on the body (px, facing right). |
| `art_faces_right` | bool | `true` | Off: the art is drawn facing left. |
| `pixel_art` | bool | `true` | Sharp pixels, not smoothed. |
| **Missing animations** | | | |
| `fallbacks` | Dictionary | `{}` | What plays instead of a missing animation, where the usual one won't do: key to key. |

### 158. `MDSAnimationClip`

**Is a:** `MDSAnimationClip` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_animation_clip.gd`

One animation of an `MDSCharacterAnimations`: what it is for (`key`) and its frames, from a spritesheet, frames picked one by one (`custom_frames`: from any sheet or picture, each with its own length and offset) or an animation of `MDSCharacterAnimations.frames`.

**Add it in Godot:** Made by the **Set up animations...** dialog, one for each state or move you give frames.

**Use it in your game:** `fps` and `loop` set how it plays, `direction` plays it in reverse or ping-pong, `timing` can stretch it to the move or attack it is for, and `frame_sounds` plays sound events on its frames (steps).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `key` | StringName | `&""` | The state or move it is for ("idle", "dash", "strike"; see `MDSAnimationKeys`), or any name a move's `MDSMove.animation` gives. |
| `sheet` | MDSSpriteSheet |  | Where its frames are. |
| `frames` |  | `PackedInt32Array()` | The frames of the sheet, in order. |
| `custom_frames` | Array[MDSAnimationFrame] | `[]` | Frames picked one by one: when there are any, they are used instead of `sheet` and `frames`. |
| `direction` | Direction | `Direction.FORWARD` | _(not documented)_ |
| `source` | String | `""` | Where it was imported from (an Aseprite file and its tag), to import it again. |
| `animation` | StringName | `&""` | Instead of a sheet: an animation of `MDSCharacterAnimations.frames`. |
| `fps` | float (range) | `12.0` | _(not documented)_ |
| `loop` | bool | `true` | _(not documented)_ |
| `frame_sounds` | Dictionary[int, StringName] | `{}` | Sounds on its frames: the frame's number as it plays (from 0) -> the event `MDSSfx` plays when that frame shows, such as `{1: &"player_footstep", 5: &"player_footstep"}` on a run. A run with step sounds here plays no stride steps. |
| `timing` | Timing | `Timing.OWN_FPS` | Fit: it plays once over the whole move, attack or death, however long that is. Where the length isn't known (a run, a leap) it plays at its own fps. |

### 159. `MDSAnimationFrame`

**Is a:** `MDSAnimationFrame` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_animation_frame.gd`

One frame of an `MDSAnimationClip` picked by itself (`MDSAnimationClip.custom_frames`): a cell of a spritesheet, a picture of its own, or part of one (an Aseprite export), with how long it shows and where it is drawn.

**Add it in Godot:** Made by the **Frames** strip of the **Set up animations...** dialog, for animations picked frame by frame.

**Use it in your game:** `duration` 2 shows a frame twice as long; `offset` nudges that frame alone.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `sheet` | MDSSpriteSheet |  | Its spritesheet, and which of its cells. |
| `index` | int | `0` | _(not documented)_ |
| `texture` | Texture2D |  | Without a sheet: the picture. |
| `region` | Rect2i | `Rect2i()` | The part of `texture` that is the frame (empty: all of it). |
| `trim` | Rect2i | `Rect2i()` | Empty space around the part, as a trimmed export leaves it: where the part sits (`position`) and how much the frame is bigger than it (`size`). |
| `duration` | float (range) | `1.0` | How long it shows, in frames of the clip's fps (2: twice as long). |
| `offset` | Vector2i | `Vector2i.ZERO` | Moves this frame alone (px, facing right). |

### 160. `MDSSpriteSheet`

**Is a:** `MDSSpriteSheet` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_sprite_sheet.gd`

A picture of animation frames in a grid, and how it is cut. Frames are numbered from 0, left to right, then down. A cell the picture ends in the middle of is no frame.

**Add it in Godot:** Made when you add a spritesheet in the **Set up animations...** dialog.

**Use it in your game:** Set the size of a frame (`cell`), and the `margin` and `separation` if the sheet has them.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `texture` | Texture2D |  | _(not documented)_ |
| `cell` | Vector2i | `Vector2i(32, 32)` | The size of one frame (px). |
| `margin` | Vector2i | `Vector2i.ZERO` | Empty pixels before the first frame. |
| `separation` | Vector2i | `Vector2i.ZERO` | Empty pixels between frames. |

### 161. `MDSCameraDirector`

**Is a:** `MDSCameraDirector` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_camera_director.gd`

Borrows an `MDSRoomCamera`'s camera for a moment when a fight needs framing, then gives it back exactly where the room's own camera would be. Add it as a child of the MDSRoomCamera, or call `MDSRoomCamera.get_director`.

- `focus_on`: hold on a node (a death, a finishing blow), optionally in slow motion.
- `frame_threat`: pull out until the player and a threat off screen are both in view.
- `reveal`: pull out to show an area (a boss's whole arena).
- `punch_in`: a short push in.
- `frame_world`: show an area beyond the room (the whole level, for `MDSLevelOverview`).

A focus beats a threat or a reveal, which beat a punch. Every view stays inside the room: a pull-out never shows anything outside the room's shape (the notches of an L or T room), and views at the room's zoom or closer stay inside a camera zone. Zoom and position glide there and back (cut, with the room camera's `MDSRoomCamera.transition_style` CUT). It works with both of the room camera's backends: with Camera2D it moves the camera itself, with Phantom Camera it takes over through a PhantomCamera2D of its own with the highest priority.

With `automatic` on it watches `watch_group` and frames an enemy that is off screen and after the player.

**Add it in Godot:** A child of the `MDSRoomCamera` (Create game scene adds it; `room_camera.get_director()` makes one).

**Use it in your game:** Borrows the camera for a moment: `frame_threat()` (keep a threat and the player in view), `reveal()` (show an area), `punch_in()`, `focus_on()` (a death, a finishing blow, with slow motion), `frame_world()` (the death overview). Boss arenas use it on their own; turn on `automatic` to frame chasing enemies off screen.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `room_camera` | MDSRoomCamera |  | The camera it borrows. Empty: its parent. |
| `min_zoom` | float (range) | `0.6` | The farthest a pull-out goes, as a share of the room camera's zoom (0.6: the view grows to at most 1/0.6 of its size). Past it the player is too small to read. |
| `glide` | float | `5.0` | How quickly zoom and position close in on their target (per second, real time). |
| `player_margin` |  | `Vector2(140, 170)` | Space kept around the player and around a threat when framing both. |
| `threat_margin` |  | `Vector2(110, 130)` | _(not documented)_ |
| `min_hold` | float | `1.0` | Nothing is framed for less than this (seconds), so the view doesn't flicker. |
| `max_release_time` | float | `1.5` | The camera is handed back after this long gliding back, even if the glide never arrives. |
| **Automatic** | | | |
| `automatic` | bool | `false` | Watch `watch_group` and frame an enemy off screen that is after the player. |
| `watch_group` | StringName | `&"enemy"` | Group of nodes `automatic` watches. |
| `engage_range` | float | `1500.0` | Enemies farther than this from the player are ignored. |
| `watch_interval` | float | `0.25` | Seconds between looks. |
| `approach_step` | float | `18.0` | Closing in by this much (px) between two looks counts as chasing. |
| `quiet_states` | PackedStringArray | `["IDLE", "PATROL", "PASSIVE", "INTRO", "INACTIVE", "DEAD", "WANDER", "REST", "SLEEP"]` | An enemy whose `state` or `current_state` enum is named with one of these is minding its own business; any other state (chase, attack...) is after the player. |

**Signals** (Node dock > Signals, to connect): `started(kind: int)`, `released`

### 162. `MDSMusic`

**Is a:** `MDSMusic` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_music.gd`

Exploration music per area for an `MDSWorldGame`: each area's `music` (a stream path in the world file) loops at its `music_volume_db`, and changing area crossfades to the next one. Walking between rooms of one area never restarts it, and an area with the same music keeps it playing.

Boss fights override it: `play_boss` starts the fight's music (the area's `boss_music` by default) from silence, and is safe to call twice; `end_boss` crossfades back to the area.

**Add it in Godot:** A direct child of the `MDSWorldGame`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSMusic`. Create game scene adds it.

**Use it in your game:** Exploration music per area (each area's `music` on the map) with cross-fades, and boss music (`play_boss()`, `end_boss()`), called by boss arenas.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game whose areas set the music. Empty: `MDSWorldGame.instance`. |
| `bus` | StringName | `&"Music"` | Audio bus of the music. A bus the project lacks falls back to Master. |
| `crossfade_time` | float | `1.5` | Seconds of crossfade between areas. |
| `boss_fade_in` | float | `1.0` | Seconds a boss's music takes to rise from silence. |
| `ambience_bus` | StringName | `&"SFX"` | Audio bus of the ambience. A bus the project lacks falls back to Master. |

### 163. `MDSSfx`

**Is a:** `MDSSfx` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_sfx.gd`

Plays the game's sound effects from an `MDSSoundBank`. It hears the kit by itself: the player's jumps (`player_jump`, `player_double_jump`), landings, steps, dashes, hurts and death, attacks and hits, parries, enemies hurt and killed, pickups and currency, abilities, breakables, switches, gates and arena doors, benches, dialogue letters and the menus (`ui_move`, `ui_confirm`, `ui_back`). Each asks for an event by name; an event with no stream is silent, so a game can start with no sound files and add them one by one.

Sounds from the world play where they happen (a small pool of `AudioStreamPlayer2D`); menu sounds play everywhere. Each event keeps to its own `cooldown` and `max_voices`, and never picks the same stream twice in a row. An attack's `swing_sound` and `hit_sound` and an enemy data's `hurt_sound` and `death_sound` win over the bank's. Steps come from the run animation's `frame_sounds` when it has them, else every `footstep_stride` px.

**Add it in Godot:** A direct child of the `MDSWorldGame`, beside `MDSMusic`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSSfx`. Create game scene adds it (named "Sfx").

**Use it in your game:** Set the bank (Scenes > **Sound bank** makes one and sets it in Project Settings), give its events sounds in the Inspector, and play. Your own scripts call `MDSSfx.play(&"event", node_or_position)`, which does nothing when the game has no MDSSfx.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `bank` | MDSSoundBank |  | The game's sounds. Empty: the bank in Project Settings (`metroidvania_developer_system/gameplay/audio/sound_bank`), or a bank of silent default events. |
| `auto_connect` | bool | `true` | Hears the kit's nodes by itself (off: only `play` makes sound). |
| `menu_sounds` | bool | `true` | Plays ui_move, ui_confirm and ui_back in the kit's menus. |
| `pool_size` | int | `24` | How many sounds can play at once, of each kind (from the world, and everywhere). |
| `footstep_stride` | float | `56.0` | Without step sounds on the run animation's frames, a step plays every this many pixels run. |

**Signals** (Node dock > Signals, to connect): `requested(event: StringName, at: Vector2, played: bool)`

### 164. `MDSSoundBank`

**Is a:** `MDSSoundBank` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_sound_bank.gd`

The game's sound effects by name: each name (`player_jump`, `enemy_hurt`, `ui_confirm`...) is an `MDSSoundEvent`. `MDSSfx` asks for the names in `DEFAULT_EVENTS` as things happen; any other name works too, from code or an animation frame (`MDSAnimationClip.frame_sounds`). A new bank has every default event, all silent.

**Add it in Godot:** MetDevSys dock > **Scenes > Sound bank** makes `res://sound_bank.tres` with every default event, sets it in Project Settings and opens it in the Inspector. Opening it again adds any default event it lacks.

**Use it in your game:** Click an event in the Inspector, drop audio files on its `streams`, and press **Play** at the top to hear it. The **Issues** tab notes how many events have no sound yet.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `events` | Dictionary[StringName, MDSSoundEvent] | `{}` | Each name's sound. |

### 165. `MDSSoundEvent`

**Is a:** `MDSSoundEvent` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/resources/mds_sound_event.gd`

One sound the game can play, such as a jump or a sword hit: one or more `streams` (one is picked at random each time, never the same one twice in a row), its loudness, a pitch range for variety, the audio bus, whether it sounds from where it happens, and limits so it never piles up (`cooldown`, `max_voices`). An event with no streams is silent.

**Add it in Godot:** In a sound bank's `events`, or on an attack's `swing_sound`/`hit_sound` or an enemy data's `hurt_sound`/`death_sound`: click the property > **New MDSSoundEvent**. The Inspector's **Play** button plays it as the game would.

**Use it in your game:** Menu sounds use the UI bus and play everywhere; world sounds use the SFX bus and play where they happen. Give steps and dialogue letters a short `cooldown`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `streams` | Array[AudioStream] | `[]` | The sounds to pick from. Empty: silent. |
| `volume_db` | float | `0.0` | Loudness (dB, 0 as recorded). |
| `pitch_min` | float | `1.0` | Each play picks a pitch between `pitch_min` and `pitch_max` (1 as recorded). |
| `pitch_max` | float | `1.0` | See `pitch_min`. |
| `bus` | StringName | `&"SFX"` | Audio bus it plays on. A bus the project lacks falls back to Master. |
| `positional` | bool | `true` | Sounds from where it happens. Off: the same everywhere, as menu sounds are. |
| `max_distance` | float | `2000.0` | How far away (px) a positional sound can still be heard. |
| `cooldown` | float | `0.0` | Seconds before it can play again (asks in between are skipped). |
| `max_voices` | int | `4` | How many of it can sound at once; one more stops the oldest. |
| `chance` | float (range) | `1.0` | How often it plays when asked for: 1 always, 0.4 four times in ten (a grunt now and then). |
| `along` | StringName | `&""` | Another event of the bank that plays along with it, with its own settings: a voice with the swing of a sword. Empty: none. |

### 166. `MDSLevelOverview`

**Is a:** `MDSLevelOverview` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_level_overview.gd`

A pull-back over the level: pictures of the rooms around the live one (`MDSRoomPictures`), each in its real place on the world map, while the camera pulls back until all of them are on screen. For a death screen (Lost in the Sky's fall), a level intro or a map preview.

Put it in an `MDSWorldGame` scene (a child of the game). `open` shows it and `close` takes it away and gives the camera back. The camera moves through the room camera's `MDSCameraDirector` (`MDSCameraDirector.frame_world`), or the game's Camera2D when there is no room camera.

Pictures already made (an `MDSRoomPictures` node makes them while the game is played) are shown at once; a room never pictured is drawn after the pull-back has started.

**Add it in Godot:** A direct child of the `MDSWorldGame`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSLevelOverview`.

**Use it in your game:** A pull-back over the rooms around the player, for a death screen or a level intro. As a child of the game, with `MDSGameplay.death_overview_time` > 0, it plays when the player dies.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game whose rooms are shown. Empty: `MDSWorldGame.instance`. |
| `scope` | MDSRoomPictures.Scope | `MDSRoomPictures.Scope.AREA` | Which rooms: the current area's, the current layer's or the whole world's. |
| `pull_time` | float | `2.4` | Seconds the pull-back takes (eased in and out). |
| `fit` | float (range) | `0.94` | Share of the screen the level fills at the end of the pull-back. |
| `margin` | float | `0.03` | Space around the level, as a share of its size. |
| `skip_after` | float | `1.0` | `show_for` can be skipped with any key or button after this many seconds. |

**Signals** (Node dock > Signals, to connect): `opened`, `closed`

### 167. `MDSRoomPictures`

**Is a:** `MDSRoomPictures` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_room_pictures.gd`

Pictures of rooms, made before they are needed: an `MDSLevelOverview` (a death screen that pulls back over the level, a map preview) shows pictures of the rooms around the live one, and building a dozen rooms at that moment would stall the game.

The cache is static (shared by every node, kept for the session) and on disk in `CACHE_DIR`, named after the room's scene path and the time it was last saved: an edited room is drawn again, an unchanged one never is. The editor's World map reads the same cache for its scene previews.

As a node in an `MDSWorldGame` scene it makes the pictures of the rooms around the player in the background: first the ones already on disk (read off the main thread), then, one room every `bake_gap` seconds, the ones never drawn (the scene loaded off the main thread first). A room drawn for a picture is a copy made only to be looked at (`strip_for_preview`): no players, enemies, cameras, sounds or UI, nothing running.

**Add it in Godot:** A direct child of the `MDSWorldGame`: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRoomPictures`. Create game scene adds it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game whose rooms are pictured. Empty: `MDSWorldGame.instance`. |
| `scope` | Scope | `Scope.AREA` | Which rooms: the current area's, the current layer's or the whole world's. |
| `start_delay` | float | `0.5` | Seconds after a room loads before any work starts. |
| `bake_gap` | float | `1.0` | Seconds between two rooms drawn (each draw costs a frame or two). |

**Signals** (Node dock > Signals, to connect): `bake_started(path: String)`, `picture_ready(path: String, texture: Texture2D)`, `all_ready`

### 168. `MDSRoomDresser`

**Is a:** `MDSRoomDresser` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/mds_room_dresser.gd`

Fits props to the floor and declutters rooms as they load (`MDSRoomDressing`), for rooms that are generated or dressed at runtime. Rooms dressed in the editor don't need it: use the Room view's Fit props to floor and Declutter, which are saved.

As a child of an `MDSWorldGame` it dresses every room the game loads; anywhere else, the room it is in (its owner, else its parent) when it enters the tree.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSRoomDresser`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `fit_to_floor` | bool | `true` | Stand the objects that stand on the floor. |
| `declutter` | bool | `true` | Separate the objects that overlap. |
| `gap` | enum | `MDSRoomDressing.GAP` | Space left between separated objects. |

**Signals** (Node dock > Signals, to connect): `dressed(room: Node, edits: Array)`

## 10. Environment effects

32 nodes that share one base (`MDSEnvironmentEffect`): hazards first, then weather, set dressing and backgrounds. Place them with the Room view's Effects tool, or set a room's or area's weather and background on the world map.

### 169. `MDSEnvironmentEffect`

**Is a:** `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_environment_effect.gd`

Base of the environment effects: weather (`MDSDustStorm`, `MDSRain`, `MDSSnowfall`, `MDSLightning`, `MDSFog`), hazards (`MDSSteamVent`, `MDSLava`) and scenery in motion (`MDSWaterfall`, `MDSWater`, `MDSLightShafts`, `MDSEmbers`, `MDSFireflies`, `MDSFallingLeaves`, `MDSHeatHaze`) and Silksong-style scenery (`MDSSilkThreads`, `MDSWisps`, `MDSGnatSwarm`, `MDSDrips`, `MDSHangingMoss`, `MDSSwayingGrass`, `MDSCobwebs`, `MDSVoidTendrils`, `MDSIncenseSmoke`, `MDSForgeSparks`). Each one covers a rectangle (`get_effect_rect`, sized by `size`) and draws it with a shader from `shaders/environment/`, in the editor too.

Three ways to use them:
- Add one like any node (Add Child Node, then search "MDS") and set it up in the inspector.
- In the Room view, pick the Effects tool and drag an effect onto the room; select one to move it, resize it from its corner and edit it in the inspector.
- Give an area (or a room, or the whole world) weather: `MDSWorldGame` adds it to every room of the area as the room loads, sized to the room (see `MDSEnvironment`).

Effects that push or hurt (a dust storm's wind, steam vents, lava, waterfalls) act on the nodes of `affect_groups` whose position is inside them. A CharacterBody2D is moved with `CharacterBody2D.move_and_collide` (wind) or has its `velocity` raised (a steam jet's launch), and `take_damage(amount)` is called to hurt it. A body can handle these itself by implementing `mds_environment_push(velocity, delta, effect)`, `mds_environment_launch(velocity, effect)` and `mds_environment_hurt(amount, effect)`. Bodies held still (not processing, like the player while `MDSWorldGame` changes rooms) are left alone.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSEnvironmentEffect` under the room's `Effects` node). Its rectangle is set by `size`.

**Use it in your game:** Every effect below has these properties too: the rectangle it covers (`size`), how strongly it shows, whether it follows the camera, and its drawing order.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(1152, 648)` | Size of the area the effect covers (px), see `get_effect_rect`. |
| `intensity` | float (range) | `1.0` | How strong it is (0: off). |
| `activation` | Activation | `Activation.ALWAYS` | _(not documented)_ |
| `fade_time` | float (range) | `1.0` | Seconds to fade in or out. |
| `trigger_margin` | float | `0.0` | How far (px) around the effect a body starts it, with PLAYER_INSIDE. |
| `fit_room` | bool | `false` | Cover the whole room. Effects of an area's or a room's weather that have it are moved and sized to the room as it loads (in the game and in the Room view's weather preview). |
| `seed_value` | int | `0` | Varies the pattern, so two effects side by side don't move in step. |
| `depth` | Depth | `Depth.AUTO` | Behind the room's tiles or in front of them (see `Depth`). BACKGROUND and FOREGROUND set `CanvasItem.z_index`; AUTO gives it back the effect's own. |
| `clip_to_cave` | bool | `true` | Draw only in the cave's open air: inside the room's shape and off the Terrain tiles (see `MDSCaveMask`). The Room view and `MDSWorldGame` give the effect the room's mask. Off: the effect covers its whole rectangle (a storm meant to show past the cave's mouth). |
| **Bodies** | | | |
| `affect_groups` | PackedStringArray | `["player"]` | Nodes in these groups are pushed or hurt by the effect and reported by `body_entered_effect`. |
| **Editor** | | | |
| `preview_in_editor` | bool | `true` | Animate it in the editor (off: it is drawn only in the game). |

**Signals** (Node dock > Signals, to connect): `body_entered_effect(body: Node2D)`, `body_exited_effect(body: Node2D)`, `body_hurt(body: Node2D, amount: float)`

### 170. `MDSLava`

**Is a:** `MDSLava` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_lava.gd`

A pool of lava (or acid, or cursed ooze): a heaving surface with a bright skin, molten flow with crust plates drifting on it, bubbles bursting, a heat glow above and embers rising. Put the rectangle in a pit: its top edge is where the surface rests. Bodies of `affect_groups` in it are hurt every `damage_interval` seconds (connect `MDSEnvironmentEffect.body_hurt` to kill or respawn the player instead).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSLava` under the room's `Effects` node). Its rectangle is set by `size`.

**Use it in your game:** A pool of lava (or acid, or ooze). With the Gameplay Kit, touching it costs `damage` health and sends the player back to safe ground. Keep `damage` low (its default, 10, kills a 5-health player).

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `liquid` | Liquid | `Liquid.LAVA` | _(not documented)_ |
| `crust_color` |  | `Color(0.16, 0.04, 0.03)` | _(not documented)_ |
| `hot_color` |  | `Color(0.95, 0.30, 0.06)` | _(not documented)_ |
| `bright_color` |  | `Color(1.0, 0.82, 0.42)` | _(not documented)_ |
| `glow_color` |  | `Color(1.0, 0.38, 0.10, 0.55)` | _(not documented)_ |
| **Motion** | | | |
| `wave_height` | float (range) | `5.0` | _(not documented)_ |
| `wave_speed` | float (range) | `1.0` | _(not documented)_ |
| `flow_speed` | float (range) | `1.0` | _(not documented)_ |
| `crust` | float (range) | `0.6` | How much of the surface is crusted over. |
| `bubbles` | float (range) | `0.5` | _(not documented)_ |
| **Above** | | | |
| `glow_height` | float (range) | `90.0` | How high the heat glow and the embers reach over the surface (px). |
| `glow` | float (range) | `0.7` | _(not documented)_ |
| `embers` | float (range) | `0.5` | _(not documented)_ |
| **Harm** | | | |
| `damage` | float | `10.0` | Damage per hit to a body in the pool. 0: none (just `MDSEnvironmentEffect.body_entered_effect`). |
| `damage_interval` | float (range) | `0.5` | _(not documented)_ |
| `contact_margin` | float | `24.0` | How far (px) over the surface a body's position still counts as in it (a player's origin is often at its middle). |

### 171. `MDSLavaFall`

**Is a:** `MDSLavaFall` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_lava_fall.gd`

Lava falls: molten rock pouring straight down over a ledge, slow and thick, with straight sides (the flow never curves). A white-hot core with straight orange streaks racing down it, dark crust plates riding down in straight lanes with glowing cracks, a bright lip where it pours over and a splash where it lands throwing molten drops, a heat glow around it, embers rising and the air wavering in the heat. `liquid` switches it to magma, acid or cursed ooze. By default it falls behind the terrain, so the rock frames it. Bodies of `MDSEnvironmentEffect.affect_groups` in it are burnt every `damage_interval` seconds (connect `MDSEnvironmentEffect.body_hurt` to kill or respawn the player instead).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSLavaFall` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `liquid` | MDSLava.Liquid | `MDSLava.Liquid.LAVA` | _(not documented)_ |
| `crust_color` |  | `Color(0.16, 0.04, 0.03)` | _(not documented)_ |
| `hot_color` |  | `Color(0.95, 0.30, 0.06)` | _(not documented)_ |
| `bright_color` |  | `Color(1.0, 0.82, 0.42)` | _(not documented)_ |
| `glow_color` |  | `Color(1.0, 0.38, 0.10, 0.55)` | _(not documented)_ |
| **Motion** | | | |
| `flow_speed` | float (range) | `170.0` | How fast it falls in its middle (px/s); its sides drag slower. |
| `crust` | float (range) | `0.45` | How much crust forms on it as it falls. |
| **Around** | | | |
| `glow` | float (range) | `0.8` | _(not documented)_ |
| `glow_spread` | float (range) | `90.0` | How far the glow, the embers and the wavering air reach out to each side (px). |
| `splash` | float (range) | `0.7` | Molten drops thrown out where it lands. |
| `splash_depth` | float (range) | `60.0` | How far below its foot the splash and the glow reach (px). |
| `embers` | float (range) | `0.6` | _(not documented)_ |
| `heat_haze` | float (range) | `0.5` | _(not documented)_ |
| **Harm** | | | |
| `damage` | float | `15.0` | Damage per hit to a body in it. 0: none (just `MDSEnvironmentEffect.body_entered_effect`). |
| `damage_interval` | float (range) | `0.4` | _(not documented)_ |
| `push_down` | float (range) | `0.0` | How hard (px/s) the falling rock presses bodies in it down. 0: it doesn't. |

### 172. `MDSSteamVent`

**Is a:** `MDSSteamVent` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_steam_vent.gd`

A vent forcing out hot steam under pressure: thin wisps curl out of it, its mouth glows as a warning, then a jet blasts out (white-hot at the vent, cooling to a dark red crest, with glitter thrown up along it), holds, and dies away. Bodies of `affect_groups` caught in the jet are thrown along it (`launch_speed`) and scalded (`damage`).

The node stands on the vent and the jet rises from it: `size` is the jet's width and length. Rotate the node to point it another way (sideways out of a wall, down from a ceiling). Rows of vents take turns with `phase_offset`.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSSteamVent` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `cycle` | Cycle | `Cycle.REPEAT` | _(not documented)_ |
| `rest_time` | float (range) | `2.5` | Seconds between eruptions (REPEAT). |
| `warning_time` | float (range) | `0.6` | Seconds the mouth glows before the jet blasts out. |
| `blast_time` | float (range) | `1.2` | Seconds the jet blasts at full length. |
| `phase_offset` | float (range) | `0.0` | Seconds before the first eruption (vents in a row can take turns). |
| **Look** | | | |
| `vent_color` |  | `Color(1.0, 0.95, 0.88)` | _(not documented)_ |
| `hot_color` |  | `Color(1.0, 0.47, 0.36)` | _(not documented)_ |
| `crest_color` |  | `Color(0.64, 0.12, 0.11)` | _(not documented)_ |
| `sparkle_color` |  | `Color(1.0, 0.74, 0.84)` | _(not documented)_ |
| `sparkles` | float (range) | `0.6` | Glitter thrown up along the jet. |
| `rise_speed` | float (range) | `1.6` | How fast the billows climb. |
| `idle_wisps` | bool | `true` | Thin wisps out of the vent between eruptions. |
| **Force** | | | |
| `launch_speed` | float (range) | `900.0` | How fast (px/s) the jet throws bodies along it. 0: it doesn't. |
| `damage` | float | `0.0` | Damage dealt once per eruption to each body caught in it. 0: none. |
| `core_width` | float (range) | `0.6` | Share of the jet's width that throws and scalds (grazing its billows is free). |

**Signals** (Node dock > Signals, to connect): `erupted`, `calmed`

### 173. `MDSRockfall`

**Is a:** `MDSRockfall` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_rockfall.gd`

Falling rocks: stones break off at the top of the rectangle (put it under a ceiling) and drop, tumbling, to crash on the ground in a puff of dust and a spray of chips, piling up there as rubble (a heap resting on the rectangle's bottom edge: put that on the floor). Pebbles trickle down between them. With `MDSEnvironmentEffect.activation` PLAYER_INSIDE the rocks start falling as the player comes near (a cave-in); MANUAL waits for `MDSEnvironmentEffect.start`. With `damage`, bodies under it are hit every `damage_interval` seconds.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSRockfall` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `rock_color` |  | `Color(0.47, 0.42, 0.37)` | _(not documented)_ |
| `rock_dark` |  | `Color(0.20, 0.17, 0.15)` | _(not documented)_ |
| `dust_color` |  | `Color(0.66, 0.60, 0.52, 0.75)` | _(not documented)_ |
| `rate` | float (range) | `0.5` | How often rocks fall (0: never). |
| `rock_size` | float (range) | `18.0` | The size of a big rock (px). |
| `gravity` | float (range) | `1400.0` | How fast they fall (px/s²). |
| **Rubble** | | | |
| `rubble` | float (range) | `0.7` | How much rubble lies on the ground. |
| `rubble_height` | float (range) | `60.0` | How high the rubble heap rises (px). |
| `dust` | float (range) | `0.7` | _(not documented)_ |
| `pebbles` | float (range) | `0.5` | _(not documented)_ |
| **Harm** | | | |
| `damage` | float | `0.0` | Damage per hit to a body under the falling rocks. 0: none (scenery). |
| `damage_interval` | float (range) | `1.0` | _(not documented)_ |

### 174. `MDSWater`

**Is a:** `MDSWater` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_water.gd`

A pool or a flooded passage: a rolling surface with a bright line along it, what is behind showing through, bent and tinted deeper toward the bottom, caustic light rippling near the surface and bubbles rising. Put the rectangle's top edge where the surface rests. Bodies of `affect_groups` going in and out are reported by `MDSEnvironmentEffect.body_entered_effect` and `MDSEnvironmentEffect.body_exited_effect` (for swimming); with `drag` they are slowed in it. With `swimmable` the Gameplay Kit's player swims in it (an `MDSSwimZone` over its rectangle).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSWater` under the room's `Effects` node). Its rectangle is set by `size`.

**Use it in your game:** A pool or flooded passage. Turn on `swimmable` for the kit's swim zone (the `swim` ability).

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `shallow_color` |  | `Color(0.25, 0.62, 0.72, 0.45)` | _(not documented)_ |
| `deep_color` |  | `Color(0.04, 0.16, 0.30, 0.85)` | _(not documented)_ |
| `surface_color` |  | `Color(0.85, 0.97, 1.0, 0.9)` | _(not documented)_ |
| `caustic_color` |  | `Color(0.75, 0.95, 1.0)` | _(not documented)_ |
| **Motion** | | | |
| `wave_height` | float (range) | `4.0` | _(not documented)_ |
| `wave_speed` | float (range) | `1.0` | _(not documented)_ |
| `refraction` | float (range) | `0.5` | _(not documented)_ |
| `caustics` | float (range) | `0.6` | _(not documented)_ |
| `bubbles` | float (range) | `0.3` | _(not documented)_ |
| **Force** | | | |
| `drag` | float (range) | `0.0` | Share of a body's speed taken away each second it is in the water (0: none). |
| `swimmable` | bool | `false` | The Gameplay Kit's player swims in it (`swim` ability; without it, it sinks): an `MDSSwimZone` over the water is added when the game runs. Off by default. |
| **MDS-SRP** | | | |
| `pipeline_water` | bool | `false` | With a pipeline Look that has an `MDSWaterPass`, the pipeline draws this water instead (reflections, ripples that splash, caustics): an `MDSWaterSurface` over the rectangle is added when the game runs, and this effect's own drawing hides while that Look runs. Without one it draws as before. |

### 175. `MDSWaterfall`

**Is a:** `MDSWaterfall` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_waterfall.gd`

A waterfall: a sheet of water pouring straight down the rectangle, with straight sides and straight streaks racing along it (the flow never curves), white water at the lip and where it plunges, and mist billowing out at its foot. What is behind shows through, bent by the water. By default it falls behind the terrain, so the rock it pours over frames it. With `push_down`, bodies under it are pressed down.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSWaterfall` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `flow_speed` | float (range) | `520.0` | How fast the water falls (px/s). |
| `water_color` |  | `Color(0.42, 0.70, 0.85, 0.72)` | _(not documented)_ |
| `foam_color` |  | `Color(0.92, 0.97, 1.0)` | _(not documented)_ |
| `refraction` | float (range) | `0.6` | How much the water bends what is behind it. |
| **Mist** | | | |
| `mist` | float (range) | `0.7` | _(not documented)_ |
| `mist_color` |  | `Color(0.85, 0.92, 0.97, 0.6)` | _(not documented)_ |
| `mist_spread` | float (range) | `90.0` | How far the mist spreads to each side of the foot (px). |
| `mist_depth` | float (range) | `70.0` | How far below the foot the mist reaches (px). |
| **Force** | | | |
| `push_down` | float (range) | `0.0` | How hard (px/s) the falling water presses bodies under it down. 0: it doesn't. |

### 176. `MDSHotWaterfall`

**Is a:** `MDSHotWaterfall` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_hot_waterfall.gd`

Hot water falls: scalding mineral water pouring straight down the rectangle, milky and pale where it runs thick, with a warm glow deep in it, straight sides and straight streaks racing along it (the flow never curves), white water at its lip and where it plunges, steam pouring off its whole length and billowing up from its foot, and the air around it wavering in the heat. By default it falls behind the terrain, so the rock it pours over frames it. Bodies of `MDSEnvironmentEffect.affect_groups` under it are scalded every `damage_interval` seconds, and pressed down with `push_down`.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSHotWaterfall` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `flow_speed` | float (range) | `420.0` | How fast the water falls (px/s). |
| `water_color` |  | `Color(0.45, 0.80, 0.80, 0.78)` | _(not documented)_ |
| `foam_color` |  | `Color(0.95, 0.98, 0.96)` | _(not documented)_ |
| `glow_color` |  | `Color(1.0, 0.72, 0.45, 0.45)` | The warm light deep in the water and in the pool it plunges into. |
| `refraction` | float (range) | `0.5` | How much the water bends what is behind it. |
| **Steam** | | | |
| `steam` | float (range) | `0.8` | _(not documented)_ |
| `steam_color` |  | `Color(0.94, 0.95, 0.96, 0.7)` | _(not documented)_ |
| `steam_rise` | float (range) | `60.0` | How fast the steam climbs (px/s). |
| `steam_spread` | float (range) | `110.0` | How far the steam drifts out to each side (px). |
| `steam_height` | float (range) | `140.0` | How far the steam climbs over the lip (px). |
| `mist_depth` | float (range) | `90.0` | How far below the foot the steam billows (px). |
| `shimmer` | float (range) | `0.6` | The air wavering in the heat beside the sheet. |
| **Force** | | | |
| `push_down` | float (range) | `0.0` | How hard (px/s) the falling water presses bodies under it down. 0: it doesn't. |
| **Harm** | | | |
| `damage` | float | `4.0` | Damage per hit to a body under it: it scalds. 0: none. |
| `damage_interval` | float (range) | `0.8` | _(not documented)_ |

### 177. `MDSRain`

**Is a:** `MDSRain` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_rain.gd`

Rain: streaks at three depths falling at an angle, splashes along the bottom of the rectangle (put it on the ground) and a low mist. A far plane falls behind the terrain. Pair it with `MDSLightning` for a storm (the "storm" weather preset does).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSRain` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `angle` | float (range) | `12.0` | Lean of the rain (degrees): positive falls toward the right. |
| `fall_speed` | float (range) | `1100.0` | How fast the drops fall (px/s). |
| `density` | float (range) | `0.55` | _(not documented)_ |
| `drop_length` | float (range) | `34.0` | _(not documented)_ |
| `drop_width` | float (range) | `1.4` | _(not documented)_ |
| `color` |  | `Color(0.72, 0.80, 0.90, 0.55)` | _(not documented)_ |
| `splashes` | float (range) | `0.6` | Splashes along the bottom edge. |
| `mist` | float (range) | `0.15` | A mist hanging low. |
| `mist_color` |  | `Color(0.45, 0.52, 0.60)` | _(not documented)_ |
| **Depth** | | | |
| `far_plane` | bool | `true` | _(not documented)_ |
| `far_z` | int | `-5` | _(not documented)_ |

### 178. `MDSSnowfall`

**Is a:** `MDSSnowfall` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_snowfall.gd`

Snowfall: soft flakes at four depths drifting down, swaying, carried by the wind. Turn up `blizzard` for driven snow streaking across. A far plane falls behind the terrain.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSSnowfall` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `fall_speed` | float (range) | `70.0` | How fast the flakes fall (px/s). |
| `wind` | float (range) | `25.0` | Sideways drift (px/s): positive toward the right. |
| `sway` | float (range) | `0.5` | _(not documented)_ |
| `flake_size` | float (range) | `3.0` | _(not documented)_ |
| `density` | float (range) | `0.5` | _(not documented)_ |
| `color` |  | `Color(0.96, 0.97, 1.0, 0.9)` | _(not documented)_ |
| `blizzard` | float (range) | `0.0` | Driven snow: faster, slanted flakes and streaks racing along. |
| **Depth** | | | |
| `far_plane` | bool | `true` | _(not documented)_ |
| `far_z` | int | `-5` | _(not documented)_ |
| **Wind** | | | |
| `push` | float (range) | `0.0` | With a blizzard, how hard (px/s) the wind shoves bodies along it. 0: never. |

### 179. `MDSFog`

**Is a:** `MDSFog` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_fog.gd`

Drifting fog or mist: warped banks rolling slowly sideways, over the whole rectangle or hugging its bottom (`ground`: marsh mist, cave floor haze). Drawn in front of the room by default; set z_index below 0 to put it behind the terrain.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSFog` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.74, 0.79, 0.84, 1.0)` | _(not documented)_ |
| `density` | float (range) | `0.5` | _(not documented)_ |
| `drift` | float (range) | `18.0` | Drift (px/s): positive toward the right. |
| `bank_size` | float (range) | `380.0` | Size of the banks (px). |
| `ground` | float (range) | `0.0` | 0 even, 1 lying along the bottom. |
| `ground_height` | float (range) | `0.35` | How high ground fog reaches, as a share of the height. |

### 180. `MDSDustStorm`

**Is a:** `MDSDustStorm` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_dust_storm.gd`

A dust storm blowing from one side: banks of dust billowing past in gusts, wisps racing ahead of them, dark grit and pale motes driven along (the wind-scoured wastes of a desert area). A far plane behind the terrain gives it depth. With `push`, the wind shoves the bodies of `affect_groups` downwind, harder in gusts.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSDustStorm` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `blows_toward` | Toward | `Toward.RIGHT` | Which way the wind blows. |
| `wind_speed` | float (range) | `420.0` | How fast the dust travels (px/s). |
| `density` | float (range) | `0.6` | How thick the banks of dust are. |
| `bank_size` | float (range) | `520.0` | Size of the banks (px). |
| `grit` | float (range) | `0.6` | Grit and motes driven along. |
| `gustiness` | float (range) | `0.5` | How much the wind rises and falls: 0 steady, 1 strong gusts. |
| `opacity` | float (range) | `0.85` | _(not documented)_ |
| **Colors** | | | |
| `dust_color` |  | `Color(0.63, 0.63, 0.61)` | _(not documented)_ |
| `shade_color` |  | `Color(0.22, 0.26, 0.30)` | _(not documented)_ |
| `grit_color` |  | `Color(0.06, 0.06, 0.07)` | _(not documented)_ |
| `mote_color` |  | `Color(0.93, 0.94, 0.96)` | _(not documented)_ |
| **Depth** | | | |
| `far_plane` | bool | `true` | A second, fainter storm behind the terrain. |
| `far_z` | int | `-5` | z of the far plane (the room's terrain is at 0, its background below -5). |
| **Wind** | | | |
| `push` | float (range) | `110.0` | How hard (px/s) the wind shoves bodies downwind at full strength; gusts shove harder. 0: it only blows dust. |

### 181. `MDSLightning`

**Is a:** `MDSLightning` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_lightning.gd`

Lightning: every few seconds a forked bolt cracks down through the sky (behind the terrain), the whole rectangle flashes and flickers, and the thunder follows. Strikes come at random within `interval`, or when you call `strike`.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSLightning` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `interval` |  | `Vector2(3.0, 9.0)` | Seconds between strikes (random within the range). 0 and 0: only `strike`. |
| `flash_strength` | float (range) | `0.75` | How bright the flash is. |
| `flash_color` |  | `Color(0.80, 0.86, 1.0)` | _(not documented)_ |
| `flash_spread` | float (range) | `0.35` | Share of the flash spread evenly over the sky, away from the bolt. |
| **Bolt** | | | |
| `bolts` | bool | `true` | Draw a bolt (off: only the flash, as from a strike out of sight). |
| `bolt_color` |  | `Color(0.85, 0.9, 1.0)` | _(not documented)_ |
| `bolt_width` | float (range) | `3.0` | _(not documented)_ |
| `forks` | int (range) | `3` | Forks off the main bolt. |
| `reach` |  | `Vector2(0.45, 1.0)` | How far down the bolt reaches, as shares of the height (random between them). |
| `bolt_z` | int | `-6` | z of the bolt: behind the terrain by default. |
| **Thunder** | | | |
| `thunder` | AudioStream |  | Played after each strike (none: silent). |
| `thunder_delay` |  | `Vector2(0.3, 1.6)` | Seconds between the flash and the thunder (random between them). |
| `thunder_volume_db` | float | `0.0` | _(not documented)_ |

**Signals** (Node dock > Signals, to connect): `struck(at: Vector2)`

### 182. `MDSLightShafts`

**Is a:** `MDSLightShafts` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_light_shafts.gd`

Shafts of light slanting down from openings above (god rays), shimmering slowly, with dust motes drifting in them. Put the rectangle's top edge where the light comes in.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSLightShafts` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(1.0, 0.94, 0.78, 0.6)` | _(not documented)_ |
| `angle` | float (range) | `18.0` | Slant (degrees): positive leans toward the right as the light goes down. |
| `spread` | float (range) | `150.0` | Average distance between shafts (px). |
| `softness` | float (range) | `0.5` | _(not documented)_ |
| `reach` | float (range) | `0.8` | How far down they reach, as a share of the height. |
| `shimmer` | float (range) | `0.5` | _(not documented)_ |
| `motes` | float (range) | `0.4` | Dust motes in the light. |

### 183. `MDSFallingLeaves`

**Is a:** `MDSFallingLeaves` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_falling_leaves.gd`

Leaves or petals drifting down: each tumbles as it falls, showing its paler back, swaying on the breeze. Each leaf takes one of three colors. A far plane falls behind the terrain.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSFallingLeaves` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color_a` |  | `Color(0.85, 0.45, 0.14)` | _(not documented)_ |
| `color_b` |  | `Color(0.72, 0.20, 0.10)` | _(not documented)_ |
| `color_c` |  | `Color(0.90, 0.70, 0.22)` | _(not documented)_ |
| `fall_speed` | float (range) | `55.0` | _(not documented)_ |
| `wind` | float (range) | `30.0` | Sideways drift (px/s): positive toward the right. |
| `density` | float (range) | `0.35` | _(not documented)_ |
| `leaf_size` | float (range) | `9.0` | Leaf length (px). |
| `spin` | float (range) | `1.0` | _(not documented)_ |
| `sway` | float (range) | `0.6` | _(not documented)_ |
| **Depth** | | | |
| `far_plane` | bool | `true` | _(not documented)_ |
| `far_z` | int | `-5` | _(not documented)_ |

### 184. `MDSFireflies`

**Is a:** `MDSFireflies` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_fireflies.gd`

Fireflies, glowing spores or glitter: motes wandering on slow loops, pulsing on and off. Pick two colors (each mote takes one). A far plane drifts behind the terrain.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSFireflies` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.85, 1.0, 0.45)` | _(not documented)_ |
| `color_b` |  | `Color(0.55, 1.0, 0.75)` | _(not documented)_ |
| `density` | float (range) | `0.35` | _(not documented)_ |
| `spacing` | float (range) | `90.0` | Average distance between motes (px). |
| `mote_size` | float (range) | `2.0` | _(not documented)_ |
| `glow_radius` | float (range) | `9.0` | Radius of each one's glow (px). |
| `speed` | float (range) | `1.0` | How fast they wander. |
| `blink` | float (range) | `0.7` | 0 always lit, 1 they blink on and off. |
| **Depth** | | | |
| `far_plane` | bool | `true` | _(not documented)_ |
| `far_z` | int | `-5` | _(not documented)_ |

### 185. `MDSWisps`

**Is a:** `MDSWisps` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_wisps.gd`

Will-o'-wisps, like the Wisp Thicket's in Silksong: ghostly flames drifting on slow, looping paths, a flickering tongue of fire trailing behind each one and licking upward, a halo lighting the air around it. Blue by default; make them orange for a haunted forge.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSWisps` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.35, 0.72, 1.0)` | The flame. |
| `core_color` |  | `Color(0.88, 1.0, 1.0)` | The heart of it. |
| `density` | float (range) | `0.6` | _(not documented)_ |
| `spacing` | float (range) | `220.0` | Average distance between wisps (px). |
| `wisp_size` | float (range) | `8.0` | _(not documented)_ |
| `glow_radius` | float (range) | `44.0` | Radius of the light around each one (px). |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `trail` | float (range) | `1.0` | How long the flame trails behind. |
| `flicker` | float (range) | `0.6` | _(not documented)_ |

### 186. `MDSEmbers`

**Is a:** `MDSEmbers` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_embers.gd`

Embers rising from fires below, wobbling and flickering out as they cool (a volcano, a burning village, a forge), or ash and soot drifting down. A far plane rises behind the terrain.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSEmbers` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `kind` | Kind | `Kind.EMBERS` | _(not documented)_ |
| `hot_color` |  | `Color(1.0, 0.80, 0.36)` | _(not documented)_ |
| `cool_color` |  | `Color(0.92, 0.22, 0.06)` | _(not documented)_ |
| `rise_speed` | float (range) | `70.0` | How fast they rise (px/s); negative: they fall. |
| `drift` | float (range) | `15.0` | Sideways drift (px/s). |
| `density` | float (range) | `0.3` | _(not documented)_ |
| `mote_size` | float (range) | `2.2` | _(not documented)_ |
| `wobble` | float (range) | `18.0` | _(not documented)_ |
| `glow` | float (range) | `0.6` | A soft halo around each one. |
| `flicker` | float (range) | `0.7` | _(not documented)_ |
| **Depth** | | | |
| `far_plane` | bool | `true` | _(not documented)_ |
| `far_z` | int | `-5` | _(not documented)_ |

### 187. `MDSGnatSwarm`

**Is a:** `MDSGnatSwarm` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_gnat_swarm.gd`

A gnat swarm, like Bilewater's in Silksong: clouds of tiny gnats buzzing around swarm centres that drift about, wings catching the light. A swarm near a node of `MDSEnvironmentEffect.affect_groups` (within `lure_radius` px) is drawn to it and gathers around its head; `lure` 0 leaves them be.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSGnatSwarm` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.08, 0.08, 0.05, 0.9)` | _(not documented)_ |
| `glint_color` |  | `Color(0.78, 0.82, 0.62, 0.6)` | Their wings catching the light (its alpha: how much). |
| `swarm_density` | float (range) | `0.5` | How many of the places a swarm could be have one. |
| `swarm_spacing` | float (range) | `320.0` | Average distance between swarms (px). |
| `swarm_size` | float (range) | `55.0` | How far a swarm spreads (px). |
| `gnats` | int (range) | `22` | Gnats in a swarm. |
| `gnat_size` | float (range) | `1.4` | _(not documented)_ |
| **Motion** | | | |
| `buzz` | float (range) | `1.0` | How fast they buzz about. |
| `drift` | float (range) | `1.0` | How fast the swarms drift. |
| `lure` | float (range) | `0.6` | How much a swarm is drawn to a body near it. |
| `lure_radius` | float (range) | `260.0` | _(not documented)_ |

### 188. `MDSHeatHaze`

**Is a:** `MDSHeatHaze` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_heat_haze.gd`

Heat haze: everything drawn behind the rectangle shimmers, rippling upward, strongest low down. Put it over lava, a forge or a desert floor. It bends what has a lower z_index than its own (28 by default: the whole room).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSHeatHaze` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `strength` | float (range) | `4.0` | How far things are bent (px). |
| `rise_speed` | float (range) | `40.0` | How fast the ripples rise (px/s). |
| `ripple_size` | float (range) | `60.0` | Size of the ripples (px). |
| `rise` | float (range) | `0.6` | 0 even, 1 strongest along the bottom and gone at the top. |
| `tint` |  | `Color(1.0, 0.62, 0.40, 0.0)` | A cast over the haze (alpha: how much). |

### 189. `MDSIncenseSmoke`

**Is a:** `MDSIncenseSmoke` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_incense_smoke.gd`

Incense smoke, like the Citadel's choral chambers in Silksong: ribbons of smoke curling up from censers along the rectangle's bottom edge (put it on a censer or a brazier), spreading and fading as they rise, an ember glowing at each censer and flecks of golden ash glinting in it.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSIncenseSmoke` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.86, 0.82, 0.93, 0.6)` | _(not documented)_ |
| `ember_color` |  | `Color(1.0, 0.74, 0.36)` | The censers' embers and the ash in the smoke. |
| `plumes` | int (range) | `1` | How many censers, spread along the bottom edge. |
| `rise_speed` | float (range) | `40.0` | _(not documented)_ |
| `spread` | float (range) | `0.6` | How wide the smoke fans out as it rises. |
| `curl` | float (range) | `1.0` | How much the ribbons curl. |
| `thickness` | float (range) | `0.6` | _(not documented)_ |
| `flecks` | float (range) | `0.4` | Golden ash in the smoke. |
| `sway` | float (range) | `1.0` | _(not documented)_ |

### 190. `MDSForgeSparks`

**Is a:** `MDSForgeSparks` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_forge_sparks.gd`

Forge sparks, like the Deep Docks' in Silksong: sparks spraying from a `source` (a forge, a grinding wheel, a cut chain; the middle of the top edge by default) in a fan, arcing down, bouncing off the rectangle's bottom edge (put it on the floor) and dying out, white-hot when thrown and cooling to red, a glow pulsing at the source. A steady stream, or bursts (a hammer striking) every `burst_interval` seconds. With `damage` they burn the bodies under them.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSForgeSparks` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color_hot` |  | `Color(1.0, 0.96, 0.76)` | _(not documented)_ |
| `color` |  | `Color(1.0, 0.62, 0.2)` | _(not documented)_ |
| `color_cool` |  | `Color(0.82, 0.18, 0.05)` | _(not documented)_ |
| `source` |  | `Vector2(0.5, 0.0)` | Where they come from, a share of the rectangle ((0.5, 0): the middle of the top edge). |
| `count` | int (range) | `48` | How many sparks are in the air at once. |
| `rate` | float (range) | `1.0` | How fast the stream runs. |
| `angle` | float (range) | `0.0` | Which way they spray, in degrees from straight down (positive: to the right; 180: up). |
| `spread` | float (range) | `70.0` | How wide the fan is, in degrees. |
| `speed` | float (range) | `420.0` | _(not documented)_ |
| `gravity` | float (range) | `900.0` | _(not documented)_ |
| `bounce` | float (range) | `0.35` | How much of their speed they keep after hitting the bottom edge (0: they land and slide). |
| `life` | float (range) | `1.3` | How long one lives (s). |
| `spark_length` | float (range) | `10.0` | _(not documented)_ |
| `glow` | float (range) | `0.6` | _(not documented)_ |
| **Bursts** | | | |
| `bursts` | bool | `false` | Bursts every `burst_interval` seconds instead of a steady stream. |
| `burst_interval` | float (range) | `1.6` | _(not documented)_ |
| **Harm** | | | |
| `damage` | float | `0.0` | Damage per hit to a body under the sparks. 0: none (scenery). |
| `damage_interval` | float (range) | `0.6` | _(not documented)_ |

### 191. `MDSDrips`

**Is a:** `MDSDrips` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_drips.gd`

Dripping water, like the Wormways' and the Deep Docks' in Silksong: drops gathering under the rectangle's top edge (a ceiling), swelling, falling and splashing on its bottom edge (the floor) in a spreading ring and a few droplets, the ceiling glinting wet. Make it green for bile, or orange for molten drips.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSDrips` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.72, 0.86, 0.96, 0.75)` | _(not documented)_ |
| `highlight` |  | `Color(1.0, 1.0, 1.0, 0.9)` | _(not documented)_ |
| `density` | float (range) | `0.6` | How many of the places a drop could form drip. |
| `spacing` | float (range) | `70.0` | Distance between drips (px). |
| `drop_size` | float (range) | `3.5` | _(not documented)_ |
| `gravity` | float (range) | `1200.0` | _(not documented)_ |
| `interval` | float (range) | `2.5` | Average seconds a drop takes to gather. |
| `splash` | float (range) | `0.7` | _(not documented)_ |
| `wet` | float (range) | `0.5` | Glints along the ceiling. |

### 192. `MDSHangingMoss`

**Is a:** `MDSHangingMoss` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_hanging_moss.gd`

Hanging moss and vines, like Greymoor's and the Moss Grotto's in Silksong: leafy strands hanging from the rectangle's top edge (put it under a ceiling), swaying in a draught, a darker layer behind. They part around the nodes of `MDSEnvironmentEffect.affect_groups` that pass through them (the player), and fall back into place behind.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSHangingMoss` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.17, 0.27, 0.13)` | _(not documented)_ |
| `tip_color` |  | `Color(0.45, 0.6, 0.27)` | Toward the tips. |
| `shadow_color` |  | `Color(0.06, 0.09, 0.06)` | The layer behind. |
| `density` | float (range) | `0.7` | _(not documented)_ |
| `strand_spacing` | float (range) | `9.0` | Distance between strands (px). |
| `strand_length` | float (range) | `140.0` | How far the longest hang (px). |
| `variation` | float (range) | `0.6` | How much their lengths vary. |
| `thickness` | float (range) | `5.0` | _(not documented)_ |
| `leaves` | float (range) | `0.6` | Leafy bumps along them. |
| **Motion** | | | |
| `sway` | float (range) | `1.0` | _(not documented)_ |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `part_radius` | float (range) | `40.0` | How far around a body strands are pushed aside (px; 0: they don't part). |
| `follow_look_wind` | bool | `true` | Sways harder in the running Look's wind (`MDSPipelineAsset.wind_strength`). |

### 193. `MDSSwayingGrass`

**Is a:** `MDSSwayingGrass` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_swaying_grass.gd`

Swaying grass, like the meadows of Silksong's Far Fields and Hollow Knight's Greenpath: blades along the rectangle's bottom edge (put it on the floor) swaying in gusts of wind, a flower on some. They bend away from the nodes of `MDSEnvironmentEffect.affect_groups` walking through them (the player) and spring back behind.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSSwayingGrass` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.12, 0.29, 0.14)` | _(not documented)_ |
| `tip_color` |  | `Color(0.46, 0.7, 0.3)` | Toward the tips. |
| `flower_color` |  | `Color(0.96, 0.86, 0.55)` | _(not documented)_ |
| `density` | float (range) | `0.85` | _(not documented)_ |
| `blade_spacing` | float (range) | `5.0` | Distance between blades (px). |
| `blade_height` | float (range) | `34.0` | _(not documented)_ |
| `variation` | float (range) | `0.5` | How much their heights vary. |
| `blade_width` | float (range) | `3.0` | _(not documented)_ |
| `flowers` | float (range) | `0.08` | A share of the blades with a flower. |
| **Motion** | | | |
| `sway` | float (range) | `1.0` | _(not documented)_ |
| `wind` | float (range) | `0.15` | Which way the wind leans them (-1 left, 1 right). |
| `follow_look_wind` | bool | `true` | Leans in the running Look's wind too (`MDSPipelineAsset.wind_strength`). |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `part_radius` | float (range) | `36.0` | How far around a body blades bend away (px). |
| `bend` | float (range) | `1.0` | How far they bend (0: bodies don't bend them). |

### 194. `MDSCobwebs`

**Is a:** `MDSCobwebs` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_cobwebs.gd`

Cobwebs, like the Weavenest's and Shellwood's in Silksong: spider webs strung across the rectangle's corners (and a whole one in its middle if you like), spokes from the corner and sagging rings between them, some torn, dew glinting along the threads. They tremble while a node of `MDSEnvironmentEffect.affect_groups` moves through them, and with `stickiness` they slow it down.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSCobwebs` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.92, 0.92, 0.96, 0.55)` | _(not documented)_ |
| `dew_color` |  | `Color(1.0, 1.0, 1.0, 0.95)` | _(not documented)_ |
| **Webs** | | | |
| `top_left` | bool | `true` | _(not documented)_ |
| `top_right` | bool | `true` | _(not documented)_ |
| `bottom_left` | bool | `false` | _(not documented)_ |
| `bottom_right` | bool | `false` | _(not documented)_ |
| `middle` | bool | `false` | A whole web in the middle. |
| `web_radius` | float (range) | `150.0` | How far a corner web reaches (px). |
| `spokes` | int (range) | `9` | _(not documented)_ |
| `rings` | int (range) | `9` | _(not documented)_ |
| `sag` | float (range) | `0.35` | How much the rings sag between spokes. |
| `thickness` | float (range) | `1.0` | _(not documented)_ |
| `dew` | float (range) | `0.5` | Dew drops along the threads. |
| `torn` | float (range) | `0.15` | Torn pieces of ring. |
| **Bodies** | | | |
| `tremble_strength` | float (range) | `0.8` | How hard they tremble when a body moves through them. |
| `stickiness` | float (range) | `0.0` | Share of a body's speed taken away each second it is in a web (0: none). |

### 195. `MDSSilkThreads`

**Is a:** `MDSSilkThreads` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_silk_threads.gd`

Silk threads, like the Weavenest's in Silksong: strands of silk drifting and turning slowly in the air, light running along them, and threads hanging from the rectangle's top edge, swaying, a bead of silk at the end of each.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSSilkThreads` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.96, 0.93, 1.0, 0.85)` | _(not documented)_ |
| `glint_color` |  | `Color(1.0, 0.82, 0.92)` | The light running along them. |
| `density` | float (range) | `0.6` | How many strands drift in the air. |
| `spacing` | float (range) | `150.0` | Average distance between drifting strands (px). |
| `strand_length` | float (range) | `120.0` | _(not documented)_ |
| **Hanging** | | | |
| `hanging` | float (range) | `0.5` | How many threads hang from the top edge (0: none). |
| `hang_spacing` | float (range) | `70.0` | Distance between hanging threads (px). |
| `hang_length` | float (range) | `0.45` | How far they hang, a share of the height. |
| **Motion** | | | |
| `sway` | float (range) | `1.0` | _(not documented)_ |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `glow` | float (range) | `0.5` | _(not documented)_ |
| `thickness` | float (range) | `1.0` | _(not documented)_ |

### 196. `MDSVoidTendrils`

**Is a:** `MDSVoidTendrils` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_void_tendrils.gd`

Void tendrils, like the Abyss's in Silksong and Hollow Knight: tendrils of black void rising from the rectangle's bottom edge (put it on the floor) out of a pool of darkness, writhing, a dark violet glow at their rims and motes of void drifting up. They lean toward the nodes of `MDSEnvironmentEffect.affect_groups` that come within `reach` px. With `damage`, a body touching them is hurt every `damage_interval` seconds.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSVoidTendrils` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` |  | `Color(0.02, 0.01, 0.04)` | _(not documented)_ |
| `glow_color` |  | `Color(0.5, 0.25, 1.0)` | Their rims and the motes. |
| `density` | float (range) | `0.75` | _(not documented)_ |
| `spacing` | float (range) | `46.0` | Distance between tendrils (px). |
| `height` | float (range) | `160.0` | How tall the tallest rise (px). |
| `variation` | float (range) | `0.5` | How much their heights vary. |
| `thickness` | float (range) | `14.0` | _(not documented)_ |
| **Motion** | | | |
| `writhe` | float (range) | `1.0` | _(not documented)_ |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `reach` | float (range) | `160.0` | How close (px) a body must come for them to reach for it (0: they don't). |
| **Look** | | | |
| `pool` | float (range) | `0.7` | The pool of darkness at their roots. |
| `motes` | float (range) | `0.4` | _(not documented)_ |
| **Harm** | | | |
| `damage` | float | `0.0` | Damage per hit to a body among them. 0: none (scenery). |
| `damage_interval` | float (range) | `0.8` | _(not documented)_ |

### 197. `MDSParallaxBackground`

**Is a:** `MDSParallaxBackground` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_parallax_background.gd`

A parallax background: layers behind the room, each moving at its own share of the camera's speed (`MDSParallaxLayer.scroll_scale`), the far ones slowest, so the distance has depth. Layers are drawn by a shader, so no art is needed (a sky, mountains, hills, forest, city, ruins, cave rock, dunes, clouds, fog, stars); a layer can also be your own picture, repeated sideways. Pick a `preset` to start from, then change its layers.

In the game it covers the whole view and follows the camera. In the editor (and the Room view) it covers its rectangle, and scrolls as you pan the view; dragging its box in the Room view moves the whole background with it (`drag_offset`). Give an area (or a room, or the world) one in the Areas tab's Parallax field: `MDSWorldGame` adds it to every room of the area as the room loads.

**Foreground.** `foreground_layers` are drawn in front of the room and the player, moving faster than it (`MDSParallaxLayer.scroll_scale` above 1): leaves, rocks or mist passing close to the camera. Pick a `foreground` preset (foliage, cave rocks, ruins, mist) or set the layers yourself; a layer that `MDSParallaxLayer.hang`s comes down from its line (foliage along the top edge). Their `MDSParallaxLayer.horizon` is a share of the room's height (1: its bottom edge). In the editor they are see-through, so the room under them can still be painted. In a Parallax field: `parallax(preset=misty_forest, foreground=foliage)`, or `parallax(preset=none, foreground=mist)` for a foreground alone (see `with_foreground`).

It draws at z_index -100: behind the room's background tiles (-10) and everything else; its foreground layers at `FOREGROUND_Z`, over the room's foreground tiles and shapes.

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSParallaxBackground` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `preset` | Preset | `Preset.DUSK_MOUNTAINS` | _(not documented)_ |
| `layers` | Array[MDSParallaxLayer] | `[]` | Farthest first. |
| `foreground` | Foreground | `Foreground.NONE` | What passes in front of the room: a `Foreground` preset (CUSTOM keeps `foreground_layers` as they are). |
| `foreground_layers` | Array[MDSParallaxLayer] | `[]` | Layers in front of the room, nearest last (see the class description). |
| `follow_camera` | bool | `true` | On: its layers scroll with the camera, each by its `MDSParallaxLayer.scroll_scale`, and in the game it covers the whole view. Off: it is a picture on its rectangle, fixed in the world: the camera moves nothing. |
| `horizon_from_view` | bool | `false` | Fits rooms of any height: each layer's `MDSParallaxLayer.horizon` is a share of the view with the camera as low as it goes in the room (on its floor), so with the player there every layer, behind the room or in front, stands where it was drawn to, however tall the room. In a room no taller than the screen it is the same as off. Off: a share of the rectangle (the room's, for the foreground). Backgrounds imported from a numbered folder have it on. |
| `drag_offset` | Vector2 | `Vector2.ZERO` | How far its box was dragged in the Room view from where it was placed (or fitted to its room): its layers, its sky and its collision moved with it, the same for any camera, in the editor as in the game. The camera sees the layers as drawn from where the box was before it was dragged, and a background fitted to its room (`MDSEnvironmentEffect.fit_room`) keeps this much past the room when the room fits it again (see `fit_to`). |
| `layers_solid` | bool | `true` | In the game, the `MDSParallaxLayer.collision` drawn on its layers is solid. Off in a room whose terrain was made from it (see `MDSRoomPainter.make_parallax_terrain`). |

### 198. `MDSParallaxLayer`

**Is a:** `MDSParallaxLayer` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_parallax_layer.gd`

One layer of an `MDSParallaxBackground`: a sky, a silhouette drawn by a shader (mountains, hills, a forest, a city, ruins, cave rock, dunes), clouds, a fog band, stars, or your own picture repeated sideways. Layers further back move less as the camera moves (`scroll_scale`).

**Add it in Godot:** FileSystem dock > right-click a folder > **Create New > Resource...** > search `MDSParallaxLayer` > Save as `.tres`. Then drag the file onto the property that takes it (or click that property > **New MDSParallaxLayer**).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `band` | Band | `Band.AUTO` | The depth band it is drawn in with MDS-SRP (blurred and fogged apart from the world by a Look with an `MDSDepthCompositePass`); see `Band`. |
| `kind` | Kind | `Kind.MOUNTAINS` | _(not documented)_ |
| `color` |  | `Color(0.16, 0.14, 0.25)` | The silhouette's color (the stars', the clouds' shadow; a picture is multiplied by it). |
| `color_top` |  | `Color(0.9, 0.9, 1.0)` | Snow on peaks, lit windows, the crest's rim, the clouds' light; the sky's top. |
| `color_bottom` |  | `Color(0.5, 0.4, 0.5)` | The haze at the silhouette's base; the sky's bottom. |
| `scroll_scale` |  | `Vector2(0.2, 0.1)` | How much the layer moves with the room: 0 stays on the screen (infinitely far), 1 moves with the room. Usually smaller vertically. |
| `horizon` | float (range) | `0.75` | Where its features stand, as a share of the background's height (0 top, 1 bottom). A foreground layer's (`MDSParallaxBackground.foreground_layers`) is a share of the room's height: 1 is the room's bottom edge, 0 its top. |
| `height` | float (range) | `220.0` | How tall its features rise (px). |
| `feature_size` | float (range) | `420.0` | How wide its features are (px). |
| `roughness` | float (range) | `0.5` | Jagged peaks, lit windows, star count... |
| `fill_below` | bool | `true` | The silhouette runs on down to the bottom of the view. |
| `haze` | float (range) | `0.3` | The air between the layer and the viewer: toward `color_bottom` near the base. |
| `alpha` | float (range) | `1.0` | _(not documented)_ |
| `hang` | bool | `false` | Hangs from `horizon` instead of standing on it: the silhouette mirrored (a picture's top edge on it, the picture the right way up), `fill_below` filling above. For a foreground's top edge: foliage, roots, stalactites. |
| `autoscroll` | float (range) | `0.0` | Drift (px/s): clouds sailing by. |
| `seed_value` | int | `0` | Varies the layer: a generated kind's shapes, and a picture's copies when it has variety (see the Picture variety group). Two layers with the same picture and other seeds look different. |
| `blend_add` | bool | `false` | Adds its light to what is behind it instead of covering it: glows, light shafts, sun rays, fog that brightens. Black stays see-through. |
| **Picture** | | | |
| `picture` | Texture2D |  | Kind PICTURE: your art, its bottom edge on the horizon, repeated sideways. |
| `picture_scale` | float (range) | `1.0` | _(not documented)_ |
| `repeat_x` | bool | `true` | _(not documented)_ |
| `center_picture` | bool | `false` | The picture's middle on the background's middle (with the camera there) instead of its left edge on x = 0: a picture drawn once (`repeat_x` off) stands centred in the room. |
| **Picture variety** | | | |
| `vary_flip` | bool | `false` | Each copy of the picture (one per repeat, or the only one) is varied at random by `seed_value`: the same seed always gives the same copies, another seed others. All 0 (and `vary_flip` off): every copy as drawn. Mirrors about half the copies. |
| `vary_gap` | float (range) | `0.0` | Space between copies, up to this share of the picture's width (0: side by side). |
| `vary_height` | float (range) | `0.0` | Moves each copy up or down by up to this many pixels. |
| `vary_size` | float (range) | `0.0` | Makes each copy bigger or smaller by up to this share (0.3: 70% to 130%). |
| `vary_tint` | float (range) | `0.0` | Makes each copy lighter or darker, and a little warmer or cooler, by up to this much. |
| **Collision** | | | |
| `collision` | Array[PackedVector2Array] | `[]` | Closed outlines that become the room's terrain, drawn in the Parallax tester. A picture's are in its own pixels (from its top-left corner), another kind's in pixels from x 0 and its horizon. Terrain does not scroll: give the layer a `scroll_scale` of 1 to stay with it. Repeated along the room with `repeat_x` (a picture without variety). |
| `collision_modes` | PackedInt32Array | `[]` | How each of the `collision` outlines collides (`Collide`); one not listed is solid. |

### 199. `MDSAnimatedBackground`

**Is a:** `MDSAnimatedBackground` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_animated_background.gd`

An animated background drawn by a shader: soft, out of focus, as if far behind the room and seen through a lens. Twenty styles (`style`): bokeh lights, an aurora, a nebula, molten blobs, deep water, ember glow, storm clouds, a forest canopy, a sunset haze, a crystal cave, a frozen night, drifting spores, a starfield, a toxic swamp, your own picture blurred, and ones made for boss rooms (a void pulse, a blood moon, an arcane vortex, the infection, holy light). Picking a style gives it its colors and pace; change them after.

The other kind of background is the parallax one (`MDSParallaxBackground`). Both can be behind a room at once: this one is the farthest (z_index -110), the parallax layers are drawn over it (-100), so a parallax without a sky layer shows it between its silhouettes.

In the game it covers the whole view and follows the camera, moving a little with it (`scroll_scale`). In the editor (and the Room view) it covers its rectangle and lies on it, so dragging its box moves the whole picture with it. Give an area, a room, the world or the boss rooms one in the Areas, Inspect and World settings tabs ("Animated bg" fields): `MDSWorldGame` adds it to the room as it loads (see `MDSEnvironment.background_for_room`).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSAnimatedBackground` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `style` | Style | `Style.BOKEH` | The look: picking one gives the background its colors, pace and blur (change them after). |
| **Colors** | | | |
| `color_a` |  | `Color("#0b0f22")` | The deep: the bottom of the sky, the dark between the lights. |
| `color_b` |  | `Color("#241a3e")` | The top of the sky. |
| `color_c` |  | `Color("#ffbf73")` | The lights: the main glow (style PICTURE: the picture's tint). |
| `color_d` |  | `Color("#8fa6ff")` | The accent (style PICTURE: a haze over it, its alpha how much). |
| **Motion** | | | |
| `speed` | float (range) | `1.0` | How fast it moves (0: still). |
| `blur` | float (range) | `0.6` | How out of focus it is: 0 sharp, 1 very soft. |
| `feature_scale` | float (range) | `1.0` | Size of its features (2: twice as big). |
| `density` | float (range) | `0.5` | How many lights, motes, stars or blobs. |
| `brightness` | float (range) | `1.0` | _(not documented)_ |
| `pulse` | float (range) | `0.0` | A throb like a heartbeat, for boss rooms (0: none). |
| `pulse_rate` | float (range) | `1.0` | Beats a second. |
| `vignette` | float (range) | `0.35` | Darkens the corners. |
| `grain` | float (range) | `0.3` | Film grain (it also hides banding in the soft gradients). |
| `scroll_scale` |  | `Vector2(0.04, 0.02)` | Following the camera, how much it moves with the room as it moves: 0 stays on the screen (infinitely far), 1 moves with the room. |
| `follow_camera` | bool | `true` | On: it lies on the screen, wherever the camera goes (moving with the room as `scroll_scale` says), and in the game covers the whole view. Off: it lies on its rectangle, fixed in the world: the camera moves nothing. |
| **Picture** | | | |
| `picture` | Texture2D |  | Style PICTURE: the image shown, blurred by `blur`. |

### 200. `MDSMachineryBackground`

**Is a:** `MDSMachineryBackground` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_machinery_background.gd`

A background of giant machinery, soft and out of focus as if far behind the room: one kind of machine at a time (`machine`), several of them at different depths, turning, swinging, pumping and glowing. They move by time alone, and they are fixed in the world: each stands at its own place in the room, so the camera pans over them as over the room. Nothing the player or anyone else does moves them.

Forty kinds, drawn by two shaders:

- gothic castle machinery, for Castlevania-style castles (`GOTHIC_IDS`, shaders/environment/machinery_gothic.gdshader): giant wheels, clockwork, clock faces, pendulums, bells, chandeliers, rose windows, hanging chains, candelabra, winches, spiked rollers, hourglasses, organ pipes, banners, astrolabes, torches, windmills, swinging axes, saw blades and castle spires;
- alien and space-station machinery, for Metroid-style worlds (`SCIFI_IDS`, machinery_scifi.gdshader): turbines, reactor cores, gyro rings, pistons, energy conduits, radar dishes, holograms, ringed planets, robot arms, drills, tesla coils, exhaust fans, bio pods, specimen tanks, data streams, laser sweeps, warp portals, crystal pylons, press hammers and cargo lifts. Picking a machine gives the background its colors, numbers and layout (hanging from above, standing along the bottom, spread about, or one big one in front); change them after.

By default it stays fixed in the world: `scroll_scale` 1, so the camera pans over it as over the room. Less makes it far away, moving slower than the room (0 stays on the screen), and `follow_camera` makes it cover the whole view in the game, wherever the camera goes (in the editor and the Room view it covers its rectangle and lies on it, so dragging its box moves the whole picture with it).

It covers its rectangle, in the game as in the editor and the Room view: given to a room (the "Animated bg" fields of an area, a room, the world or the boss rooms), the whole room. The rectangle is cut into screen-sized cells (about 1152 x 648 px, `CELL_SIZE`), each with `count` machines of its own laid out on it, so a big room has machinery all over and every screen of it looks like one. Values: `clockwork`, `turbines(count=8)`, or after a style (`storm_clouds, castle_spires`: then it draws no backdrop of its own).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSMachineryBackground` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `machine` | Machine | `Machine.CLOCKWORK` | The kind of machine: picking one gives the background its colors, numbers and layout. |
| `count` | int (range) | `10` | How many on each screen-sized cell of the rectangle (up to 12). |
| **Look** | | | |
| `back_top` |  | `Color("#0a0705")` | _(not documented)_ |
| `back_bottom` |  | `Color("#2a1c0c")` | The bottom of the backdrop, and the haze the far machines fade into. |
| `metal_color` |  | `Color("#3a2a18")` | The machines' iron, stone or steel. |
| `light_color` |  | `Color("#ffd27a")` | Their lights: flames, lit windows, energy. |
| `accent_color` |  | `Color("#8a6a34")` | Their other material (bronze, cloth, crystal) and second light. |
| `blur` | float (range) | `0.55` | How out of focus they are (0 sharp, 1 very soft). |
| `speed` | float (range) | `1.0` | How fast they move (0: still). |
| `brightness` | float (range) | `1.0` | _(not documented)_ |
| `haze` | float (range) | `0.6` | How much the far ones fade into the haze. |
| `vignette` | float (range) | `0.4` | _(not documented)_ |
| `grain` | float (range) | `0.25` | _(not documented)_ |
| `backdrop` | bool | `true` | Draw a backdrop of its own (off: only the machines, over whatever is behind, an animated background's style for one). |
| **Camera** | | | |
| `scroll_scale` | enum | `Vector2.ONE` | How much it moves with the room as the camera moves: 1 (the default) is fixed in the world, the camera panning over it as over the room; less is farther away, moving slower; 0 stays on the screen. |
| `follow_camera` | bool | `false` | On: it moves with the camera as `scroll_scale` says, and in the game covers the whole view, wherever the camera goes. Off (the default): it covers its rectangle, fixed in the world: the camera moves nothing. |

### 201. `MDSCreatures`

**Is a:** `MDSCreatures` → `MDSEnvironmentEffect` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/nodes/environment/mds_creatures.gd`

A background of living things, made for boss rooms: one kind of creature at a time, many of them, each glowing and carrying its own light, which lights their habitat behind them as they move. Twenty kinds (`creature`): bees and wasps around their hive, lumaflies, moths and butterflies, dragonflies, a flock of small birds, crows circling, bats, firebirds, spiders hanging on silk and crawling, beetles, centipedes, snails leaving glowing trails, crabs, jellyfish, glowfish, eels, owls watching from their perches, worms coming up out of the earth.

Drawn soft and out of focus, the far ones smaller and blurrier. Being a background, nothing in it collides or hurts: the fight goes on in front of it. It watches the player (the nodes of `MDSEnvironmentEffect.affect_groups`) all the same:
- the faster the player moves, the more stirred up they get (`activity`): flocks scatter, spiders climb their threads, beetles run, snails stop, worms come up;
- a sudden jolt (a jump, a dash, a hit) startles them; `startle` does it from code;
- those near the player on screen glow brighter (`proximity_glow`);
- the game can keep them stirred with `excitement` (a boss's second phase).

Used as the background of a room, an area's boss rooms or the world's (the "Animated bg" fields take a creature id, like `bats`, or a style and a creature: `blood_moon, bats`), their light takes the area's color (`area_tint`).

**Add it in Godot:** Room view > **Effects** tool (or Scene dock > **Add Child Node** > search `MDSCreatures` under the room's `Effects` node). Its rectangle is set by `size`.

**Inspector properties** (plus those of `MDSEnvironmentEffect`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `creature` | Creature | `Creature.BEES` | The kind: picking one gives the background its colors, habitat, numbers and pace. |
| `count` | int (range) | `26` | How many (up to 32). |
| **Look** | | | |
| `glow_color` |  | `Color("#ffb43a")` | Their light, and the parts of them that glow. |
| `body_color` |  | `Color("#1e1408")` | Their bodies (dark: silhouettes lit by their own glow). |
| `habitat` | Habitat | `Habitat.HIVE` | Where they live, drawn behind them. |
| `back_color_a` |  | `Color("#170c03")` | The habitat's dark, and its features. |
| `back_color_b` |  | `Color("#6b3d0c")` | _(not documented)_ |
| `backdrop` | float (range) | `1.0` | How much of the habitat is drawn behind them (0: only the creatures, over another background). |
| `creature_size` | float (range) | `0.028` | Size of one (a share of the view's height). |
| `blur` | float (range) | `0.5` | How out of focus they are. |
| **Light** | | | |
| `light_radius` | float (range) | `0.14` | How far each one's light reaches (a share of the view's height). |
| `light_strength` | float (range) | `1.0` | _(not documented)_ |
| `ambient` | float (range) | `0.3` | Light on the habitat with no creature near. |
| `area_color` |  | `Color(0, 0, 0, 0)` | The color of the area this background is in (`MDSWorldGame` and the Room view set it). Transparent: none. |
| `area_tint` | float (range) | `0.35` | How much their light takes the area's color. |
| **Behavior** | | | |
| `movement` | Movement | `Movement.SWARM` | Together (a swarm, a flock, a school, circling as one) or each on its own: every one wanders to places of its own, in its own direction and at its own pace, turning away from the player. For the kinds that live together (see `GROUP_MOTIONS`); the others go their own ways anyway. In a background field: `bees(movement=individual)`. |
| `speed` | float (range) | `1.0` | How fast they go. |
| `reactivity` | float (range) | `0.8` | How much the player's moving about stirs them up (0: they ignore it). |
| `proximity_glow` | float (range) | `0.6` | How much brighter those near the player glow. |
| `excitement` | float (range) | `0.0` | Kept stirred up by the game (0..1), whatever the player does: a boss's second phase. |
| `scroll_scale` |  | `Vector2(0.04, 0.02)` | Following the camera, how much they move with the room as it moves: 0 stays on the screen (far away), 1 moves with the room. |
| `follow_camera` | bool | `true` | On: they live on the screen, wherever the camera goes (moving with the room as `scroll_scale` says), and in the game cover the whole view. Off: they live in the effect's rectangle, fixed in the world: the camera moves nothing. |

## 11. MDS-SRP: the 2D render pipeline

Glow, light, fog and color for the whole picture, picked as a **Look** for the world, an area or a room. Optional, and it needs the Forward+ or Mobile renderer: with Compatibility the game draws as usual. The full guide is `addons/MetroidvaniaDeveloperSystem/rendering/README.md`.

A Look is a list of passes run in order; the passes come after the nodes below.

### 202. `MDSPipeline`

**Is a:** `MDSPipeline` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_pipeline.gd`

MDS-SRP's 2D render pipeline: runs an `MDSPipelineAsset` (a "Look") on the game's picture.

Each render layer of the asset is a SubViewport sharing the game's World2D and drawing only the CanvasItems on its cull mask (see `MDSRenderLayers`); every frame, on the render thread, the asset's passes (compute shaders) process the "world" layer in a ping-pong chain, and the result is shown full-screen on a `CanvasLayer` (`output_canvas_layer`). The screen itself then draws only the UI layer, so HUDs and menus on higher CanvasLayers stay sharp.

Add one to the game scene (or let `MDSWorldGame` add it from the world's Look) and swap `asset` at any time: per area, per room, or with an `MDSPipelineZone`.

Needs the Forward+ or Mobile renderer; with Compatibility (or headless) it does nothing and the game draws as usual. Nothing runs in the editor.

**Add it in Godot:** `MDSWorldGame` adds it by itself when the world, an area or a room has a **Look** (World settings, Areas tab, Inspect tab). In a scene with no world: Scenes > Rendering > **Add pipeline to scene**.

**Use it in your game:** Pick Looks in the panel and forget about it. From code, `MDSPipeline.switch_look(look, time)` changes the Look. F9 shows what each pass costs.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `asset` | MDSPipelineAsset |  | The Look run. Null: the pipeline is off and the game draws as usual. |
| `transition_time` | float (range) | `0.8` | Seconds a new Look takes to fade in over the old one (0: at once). The first Look of a run always shows at once. |
| `output_canvas_layer` | int | `0` | The CanvasLayer the picture is shown on. Keep HUDs on higher layers: CanvasLayers below it are covered. |
| `quality` | int (enum) | `0` | Overrides the Look's quality (a graphics option): 0 the Look's, 1 low, 2 medium, 3 high, 4 ultra, 5 auto (picked from the graphics card by `MDSGpuTier`, stepped down while frames run slower than `auto_target_fps`). One of: `Look's`, `Low`, `Medium`, `High`, `Ultra`, `Auto`. |
| `auto_target_fps` | float (range) | `60.0` | Frames per second the Auto quality keeps. |
| `auto_tag` | bool | `true` | Puts everything drawn on CanvasLayers (HUDs, menus) on the UI layer, and gives the parents of emissive and distortion items those bits, as nodes enter the tree. |
| `actor_groups` | PackedStringArray | `["player", "enemy", "enemies", "npc"]` | Nodes of these groups are put on the Actor render layer (rim light, outlines that read it) while the Look draws that layer. A node in the group "mds_no_actor" is left alone. |
| `layers_3d` | PackedStringArray | `[]` | Render layers whose SubViewport also draws the 3D world (with a Camera3D an add-on puts in it, see `get_layer_viewport`), under the 2D items, so the Look's passes run over 3D too. MDS draws no 3D itself: this is for add-ons such as MDS 2.5D. Empty: no layer draws 3D. |
| **Debugging** | | | |
| `profiling` | bool | `false` | Measures what each pass costs on the GPU (`get_stats`, the `MDSPipelineStats` overlay). |
| `debug_view` | String | `""` | Shows something other than the finished picture: "" (the picture), "layer:<name>" (a render layer: layer:emissive), "shared:<name>" (what a pass made for later ones: shared:light_buffer), "pass:<n>" (the picture after pass n, counted from 0), "luminance" (brightness as a heat map). `get_debug_views` lists what the running Look offers. |
| `stats_key` | Key | `KEY_F9` | A key that shows and hides the stats overlay in debug builds (KEY_NONE: none). |
| `fixed_time` | float | `-1.0` | Time the passes see, in seconds (negative: the real clock). Fixed for tests and screenshots, so grain, flicker and drifting fog hold still (and every frame steps 1/60 s, for eye adaptation). |

**Signals** (Node dock > Signals, to connect): `asset_changed(asset: MDSPipelineAsset)`, `transition_finished`, `quality_changed(quality: int)`, `layers_rebuilt`

### 203. `MDSPipelineAsset`

**Is a:** `MDSPipelineAsset` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_pipeline_asset.gd`

A "Look": which render layers exist and which passes run on them, in order (the URP asset of MDS-SRP). `MDSPipeline` runs one; a world, an area or a room picks one in the MetDevSys panel (its Look field) and `MDSWorldGame` swaps it as the player walks between them. An `MDSPipelineZone` swaps it inside a room.

Recommended pass order: Distortion, Bloom, God rays, Grade, then the display-space passes (Outline, Pixelate, Posterize, CRT) on the graded picture.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDSPipelineAsset`, or **New MDSPipelineAsset** on the property that takes it: a pipeline's `asset`, or a zone's `look_asset`. The panel's **Look** fields list it under **Your Looks**.

**Use it in your game:** A Look of your own: copy a ready-made one from `rendering/presets/`, then add, remove and tune its `passes`. `ambient_color` and `ambient_level` darken a cave, `fog_color` tints the distance, `glow_by_group` makes whole groups glow.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `layers` | Array[MDSLayerDef] | `[]` | The layers drawn each frame. One must be named "world". |
| `passes` | Array[MDSRenderPass] | `[]` | The passes, run in order on the "world" picture. |
| `ui_cull_mask` | int | `MDSRenderLayers.UI` | Visibility layers the screen still draws over the picture (the HUD). World layers must NOT be in here, or the world is drawn twice. |
| `quality` | Quality | `Quality.HIGH` | Low: bloom blurs once, god rays take 16 samples, distortion is off. Medium: 32 samples and the passes' own settings. High: everything as set, 48 samples. Ultra (for strong graphics cards): High plus soft shadows and steadier bloom. |
| **Depth fog** | | | |
| `fog_color` | Color | `Color(0.55, 0.70, 0.85)` | The haze far layers fade into (`MDSDepthLayer` reads it from the running pipeline). |
| `fog_desaturate` | float (range) | `0.3` | How grey far layers turn, at full depth. |
| **Light** | | | |
| `ambient_color` | Color | `Color.WHITE` | The light everything gets without a lamp nearby, with an `MDSLightPass` (white at 1: the art as painted; lower in caves and at night). Lights add to it. |
| `ambient_level` | float (range) | `1.0` | How strong `ambient_color` is (0: pitch dark except for lights and glowing things). |
| **Glow** | | | |
| `glow_by_group` | Dictionary[StringName, MDSGlowProfile] | `{}` | Groups whose members glow while this Look runs, and how (`MDSGlow`): "player", "enemy", "boss", "pickup"... The pipeline adds a glow to each member's sprite (the member itself, or its first Sprite2D or AnimatedSprite2D) and takes it away when the Look changes. A member that has an MDSGlow of its own, or is in the group "mds_no_glow", is left alone. |
| `normal_groups` | PackedStringArray | `[]` | Groups whose members get a shape for the lights while this Look runs (`MDSNormalMap`, for an `MDSLightPass` with normal mapping): "player", "enemy", "boss"... Added to each member's sprite like the glow; a member with an MDSNormalMap of its own, or in the group "mds_no_normal", is left alone. |
| **Wind** | | | |
| `wind_direction` | Vector2 | `Vector2(1, 0)` | Which way the wind blows foliage (`MDSWind`: sway shaders, swaying grass, hanging moss). |
| `wind_strength` | float (range) | `0.0` | How hard (0 still air; 1 a strong wind). |
| `gust` | float (range) | `0.3` | How gusty (0 steady). |

### 204. `MDSLookVolume`

**Is a:** `MDSLookVolume` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_look_volume.gd`

Changes some settings of the running Look near a place, blending them in as the camera comes close: a warm clearing in a cold wood, mist over a marsh, a dark corner (like a Unity Volume). Its `override` lists what changes. Inside its rectangle (`size`, centred on the node) it applies fully, and fades out over `blend_distance` pixels around it. Several volumes stack in `priority` order. Needs no physics.

A volume changes numbers; to swap passes (add heat haze where there was none), use an `MDSPipelineZone` instead.

**Add it in Godot:** Scenes > Rendering > **Add Look volume** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSLookVolume`.

**Use it in your game:** Place it over a clearing or a marsh, set its `size` and `blend_distance`, and give it an `MDSLookOverride`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `override` | MDSLookOverride |  | What it changes. |
| `size` | Vector2 | `Vector2(256, 256)` | The rectangle where it applies fully, centred on the node (scaled and turned with it). |
| `blend_distance` | float (range) | `128.0` | How far around the rectangle it fades out, in pixels (0: a hard edge). |
| `weight` | float (range) | `1.0` | How much of it applies at most (0..1). |
| `priority` | int | `0` | Volumes of higher priority apply after (over) lower ones. |
| `global_volume` | bool | `false` | Applies everywhere, wherever the camera is (a whole room's grade). |

### 205. `MDSLookOverride`

**Is a:** `MDSLookOverride` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_look_override.gd`

A few settings of a Look to change, without making a whole new Look: a warmer tint in a clearing, thicker fog in a marsh, a darker ambient at night. Only the settings it lists change (like ticking "override" on a Unity Volume); the rest stay the running Look's.

`values` maps a key to a value. A key is `"<pass class>/<property>"` for a pass's setting (`"MDSGradePass/tint"`, `"MDSBloomPass/intensity"`) or `"look/<property>"` for the Look's own (`"look/fog_color"`, `"look/ambient_level"`). An `MDSLookVolume`, `MDSPipeline.set_override` or a room's look_override blends it in by a weight: numbers, colors and vectors blend smoothly; on/off settings, choices and textures switch at half weight, except the grade's LUT, which fades through `MDSGradePass.lut_b`.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDSLookOverride`, or **New MDSLookOverride** on the property that takes it: a volume's or a blend's `override`.

**Use it in your game:** List only what should change in `values`, for example `MDSGradePass/tint` or `look/fog_color`. The rest stays the running Look's.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `values` | Dictionary | `{}` | _(not documented)_ |

### 206. `MDSLookBlendByFlag`

**Is a:** `MDSLookBlendByFlag` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_look_blend_by_flag.gd`

Blends an `MDSLookOverride` into the running Look by a Gameplay Kit flag: a region whose colors come back once you heal it (`override` "restored" while the flag is on), a "withered" grade until a boss falls, night after an event. A flag holding a number from 0 to 1 blends by that much (a region healed bit by bit). Without a Gameplay Kit, set `progress` from code.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSLookBlendByFlag`.

**Use it in your game:** Name a story `flag` and an `override`: the forest's colors come back over `fade_time` seconds once the boss is beaten and the flag is set.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `override` | MDSLookOverride |  | What blends in. |
| `flag` | String | `""` | The Gameplay Kit flag read. Empty: only `progress` counts. |
| `weight_when_on` | float (range) | `1.0` | The weight while the flag is on (true or a non-zero number other than a 0..1 share). |
| `weight_when_off` | float (range) | `0.0` | The weight while it is off. |
| `fade_time` | float (range) | `2.0` | Seconds the change takes. |
| `priority` | int | `50` | Overrides of higher priority apply over lower ones. |
| `progress` | float (range) | `0.0` | The weight from code (0..1), when no flag is set or no Gameplay Kit runs. |

### 207. `MDSPipelineZone`

**Is a:** `MDSPipelineZone` → `Area2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_pipeline_zone.gd`

Swaps the running `MDSPipeline`'s Look while the player is inside (like a Unity Volume): a glowing grotto inside a dark cave, a hot vent's haze. Give it a CollisionShape2D for its area. When the player leaves, the Look it replaced comes back (`restore_on_exit`).

**Add it in Godot:** Scenes > Rendering > **Add Look zone** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSPipelineZone`.

**Use it in your game:** Size its CollisionShape2D over the place and pick a `look` (or your own `look_asset`).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `look` | String | `"spirit_forest"` | The Look inside: a ready-made id (spirit_forest, ember_depths...) or an MDSPipelineAsset path. |
| `look_asset` | MDSPipelineAsset |  | Or an asset directly (wins over `look`). |
| `trigger_groups` | PackedStringArray | `["player"]` | Nodes of these groups trigger it. |
| `restore_on_exit` | bool | `true` | Put the previous Look back on exit. |
| `transition_time` | float (range) | `-1.0` | Seconds the Looks take to fade into each other (negative: the pipeline's transition_time). |

### 208. `MDSGlow`

**Is a:** `MDSGlow` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_glow.gd`

Makes the object it is under glow, part by part, through the running `MDSPipeline`: the player's eyes and a soft halo around them, an enemy's markings, a boss's aura, glowing plants and lamps. Add it under a `Sprite2D`, an `AnimatedSprite2D` or a `TileMapLayer` (Scenes > Rendering > Selection: glow), or let the Look add it to whole groups (`MDSPipelineAsset.glow_by_group`).

**Which parts glow**: a glow mask, a copy of the sprite sheet keeping only the glowing parts (eyes, lanterns, runes) and transparent elsewhere, named like the sheet with "_glow" added (hero.png and hero_glow.png) or set in `mask`. Without one, the brightest pixels glow (`MDSGlowProfile.bright_threshold`).

It draws a copy of the object, kept in step every frame (animation frame, flip, position), on the emissive layer only, so the object itself stays exactly as painted and only its glowing parts bloom; the aura is drawn outside the outline. Without a pipeline (the Compatibility renderer, or no Look) it adds a softer glow straight over the picture instead, so a game still glows everywhere (`MDSGlowProfile.fallback`).

**Add it in Godot:** Select the sprites, then Scenes > Rendering > **Selection: glow (per object)**. By hand: **Add Child Node** under the sprite > search `MDSGlow`.

**Use it in your game:** Lanterns, eyes and runes that glow while the rest stays as painted. For exact parts, make a mask with **Selection: make glow masks** and paint over it.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `profile` | MDSGlowProfile |  | How it glows. Empty: a plain profile (the brightest pixels, no aura). |
| `mask` | Texture2D |  | Which parts glow, painted like the sprite sheet. Empty: the sheet's "_glow" file if there is one, else the brightest pixels. |
| `target` | NodePath |  | The object that glows. Empty: the node it is under. |

### 209. `MDSGlowProfile`

**Is a:** `MDSGlowProfile` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_glow_profile.gd`

How an `MDSGlow` makes one object glow: which parts shine and how strongly (the core), the soft halo around its outline (the aura), a slow pulse, and the light it throws on what is around it. A Look gives whole groups a profile (`MDSPipelineAsset.glow_by_group`: the player, the enemies, the bosses); `preset` makes the usual ones.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDSGlowProfile`, or **New MDSGlowProfile** on the property that takes it: a glow's `profile`, or a Look's `glow_by_group`.

**Use it in your game:** Start from a preset and share one profile between all enemies of a kind.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `color` | Color | `Color(0.72, 0.95, 1.0)` | The glow's colour (the aura's, and the core's where `art_color` is below 1). |
| `strength` | float (range) | `3.0` | How strongly the glowing parts shine (1: as painted; higher blooms more). |
| `art_color` | float (range) | `1.0` | How much the glowing parts keep their own painted colour (1) instead of `color` (0). |
| `bright_threshold` | float (range) | `0.75` | Without a glow mask, which pixels glow: those at least this bright (0: the whole object, 1: none). A mask (a copy of the sprite sheet keeping only the glowing parts, named like the sheet with "_glow" added) always wins. |
| **Aura** | | | |
| `aura` | float (range) | `0.0` | A soft halo around the object's outline, outside it (the object itself is not tinted): 0 none. |
| `aura_size` | float (range) | `6.0` | How far the halo reaches beyond the outline, in pixels of the sprite. |
| **Pulse** | | | |
| `pulse` | float (range) | `0.0` | A slow breathing of the glow (0 steady, 1 down to nothing). |
| `pulse_speed` | float (range) | `0.5` | Pulses a second. |
| **Light** | | | |
| `self_lit` | bool | `false` | The glowing parts are not darkened in dark places (they light themselves, with an `MDSLightPass`). |
| `light_radius` | float (range) | `0.0` | A soft light that follows the object and lights what is around it (0: none), in pixels. |
| `light_energy` | float (range) | `0.6` | How bright that light is. |
| **Without a pipeline** | | | |
| `fallback` | bool | `true` | When no pipeline runs (the Compatibility renderer, or a game without a Look) the glow is drawn straight over the picture, softer: no bloom, but still a glow. |
| `fallback_strength` | float (range) | `0.35` | How strong that drawn glow is. |

### 210. `MDSNormalMap`

**Is a:** `MDSNormalMap` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_normal_map.gd`

Gives the object it is under a shape for the lights of an `MDSLightPass` with `MDSLightPass.normal_mapping`: lamps light the side that faces them and leave the far side darker, so a sprite looks round instead of flat. Add it under a `Sprite2D`, an `AnimatedSprite2D` or a `TileMapLayer` (Scenes > Rendering > Selection: normal map), or let the Look add it to whole groups (`MDSPipelineAsset.normal_groups`).

**Which way the surface faces**: a normal map painted like the sprite sheet (OpenGL style, green up), named like the sheet with "_n" or "_normal" added (hero.png and hero_n.png), or set in `normal_texture`. Without one a sprite's is made from its art: the outline rounded off (`strength`) and the brightness as small bumps (`detail`). A tile layer needs a painted one (its tiles sit side by side in the sheet, so the outline can't be found).

Like `MDSGlow` it draws a copy of the object, kept in step every frame, on the Normal render layer only, so the object itself is untouched. Without a pipeline it draws nothing.

**Add it in Godot:** Select the sprites, then Scenes > Rendering > **Selection: normal map (per object)**. By hand: **Add Child Node** under the sprite > search `MDSNormalMap`.

**Use it in your game:** Makes lamps shape a character. It shows only in a Look whose `MDSLightPass` has `normal_mapping` on.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `normal_texture` | Texture2D |  | A painted normal map. Empty: the sheet's "_n" or "_normal" file if there is one, else made from the art. |
| `strength` | float (range) | `2.0` | Made from the art: how round the outline looks (0: flat). |
| `bevel` | int (range) | `4` | Made from the art: how far in from the outline it rounds off, in sheet pixels. |
| `detail` | float (range) | `0.3` | Made from the art: how much its brightness shows as bumps (0: none; 1: dark is low, bright high). |
| `target` | NodePath |  | The object. Empty: the node it is under. |

### 211. `MDSLight`

**Is a:** `MDSLight` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_light.gd`

A soft round light for MDS-SRP's 2D lighting (`MDSLightPass`): it brightens what is around it in the Look's ambient light, the glow of a lantern, a glowing mushroom, the player's own light in a dark cave. Cheap (computed on the GPU from a list, not drawn): use hundreds. It can flicker (a torch), pulse (a heartbeat of light) and cast shadows from occluders (render layer 8, Scenes > Rendering > Selection: casts shadows).

`MDSLights.light_at` tells gameplay how lit a point is (`MDSLightSensitive`).

**Add it in Godot:** Scenes > Rendering > **Add light** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSLight`.

**Use it in your game:** A lantern or a glowing plant in a dark Look: set `radius`, `color` and `energy`, a little `flicker` for a flame, and `shadows` for the few lights that need them.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `radius` | float (range) | `160.0` | How far it reaches, in pixels. |
| `color` | Color | `Color(1.0, 0.85, 0.6)` | _(not documented)_ |
| `energy` | float (range) | `1.0` | Brightness at its middle (1: as bright as full daylight). |
| `falloff` | float (range) | `2.0` | How it fades toward its edge: 1 a straight fade, 2 soft (most light near the middle), 0.5 a broad disc. |
| **Movement** | | | |
| `flicker` | float (range) | `0.0` | Random flicker, like a flame (0 steady, 1 wild). |
| `flicker_speed` | float (range) | `8.0` | Flickers a second (about). |
| `pulse` | float (range) | `0.0` | A smooth pulse (0 none, 1 down to nothing). |
| `pulse_speed` | float (range) | `0.5` | Pulses a second. |
| `seed` | int | `0` | Makes two lights with the same settings flicker differently. |
| **Shadows** | | | |
| `shadows` | bool | `false` | Occluders (render layer 8) block it. Costs more: a Look shadows a few lights at most. |
| **Gameplay** | | | |
| `counts_for_gameplay` | bool | `true` | `MDSLights.light_at` counts it (how lit a point is for gameplay). Off for light that is only for show, like the light around a glowing player, so the player isn't always "in the light". |

### 212. `MDSLightShape`

**Is a:** `MDSLightShape` → `Polygon2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_light_shape.gd`

Light of any shape for MDS-SRP's 2D lighting: a beam through a window, light pooling under a lamp, a glowing crack. Draw its polygon (or give it a texture: a soft gradient works well); its color and alpha are the light added. In the game it is drawn on the Light render layer (bit 7) only, so it lights the world without being seen. Needs a Look with an `MDSLightPass`.

**Add it in Godot:** Scenes > Rendering > **Add light shape** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSLightShape`.

**Use it in your game:** Draw the polygon of a window's beam or a pool of light.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `energy` | float (range) | `1.0` | Brightness: multiplies its color. |

### 213. `MDSLightSensitive`

**Is a:** `MDSLightSensitive` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_light_sensitive.gd`

Light as a game mechanic: tells when `MDSLight`s light its spot, and can show or hide a node with it. Platforms that exist only in light, thorny growth that pulls back from it, a door that opens when a lantern is brought near, enemies that flee it. Worked out on the CPU from the lights (`MDSLights.light_at`), so it works with any renderer, pipeline or not.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSLightSensitive`.

**Use it in your game:** Put it on a platform that exists only in light: set `target` and `mode`, or connect `lit` and `unlit` for anything else.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `threshold` | float (range) | `0.3` | How much light counts as lit (1: about a light's full brightness at its middle). |
| `mode` | Mode | `Mode.SIGNAL_ONLY` | What it shows or hides. |
| `target` | NodePath |  | The node shown or hidden (its collision shapes turn on and off with it). Empty: the parent. |
| `count_ambient` | bool | `false` | Also counts the running Look's ambient light (a bright room lights everything). |
| `fade_time` | float (range) | `0.25` | Seconds the target takes to fade in or out. |

**Signals** (Node dock > Signals, to connect): `lit`, `unlit`

### 214. `MDSGodRaySource`

**Is a:** `MDSGodRaySource` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_god_ray_source.gd`

Place at a light (the sun, a lantern, a glowing seed): the `MDSPipeline` sends up to `MAX` of them (directional ones first, then the nearest the screen's middle) to the `MDSGodRayPass` each frame, each with its own color. A **directional** source is a sun off the screen: its shafts all run along `direction`.

**Add it in Godot:** Scenes > Rendering > **Add god-ray source** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSGodRaySource`.

**Use it in your game:** Move it to the sun or a lamp. For a sun off the screen turn on `directional`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `strength` | float (range) | `1.0` | Scales the pass's intensity for this source's shafts. |
| `color` | Color | `Color.WHITE` | Color of its shafts (multiplied with the pass's tint). |
| `radius` | float (range) | `0.0` | Only light within this distance (px) of the source makes shafts (a lantern among other lights). 0: any. |
| `directional` | bool | `false` | A sun off the screen: shafts run along `direction` instead of out from this point. |
| `direction` | Vector2 | `Vector2(0.35, 1.0)` | Which way the light travels (directional sources): down and to the right by default. |

### 215. `MDSDepthLayer`

**Is a:** `MDSDepthLayer` → `Parallax2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_depth_layer.gd`

A parallax layer with depth fog: the farther it is (`depth` 0 near, 1 far), the more it fades into the fog color and the greyer it gets, the way distance looks through air. One number per layer; the color comes from the running Look (`MDSPipelineAsset.fog_color`), so a new area's Look recolors every layer. Works with or without a pipeline (it is a canvas shader), and shows in the editor.

Typical depths: far background 0.6 to 0.8, middle 0.35, the gameplay layer 0, a foreground in front of the player below 0 (-0.3). Its CanvasItem children draw with its material (Use Parent Material is set on those without one of their own).

With MDS-SRP it is also drawn in a depth band (`band`): a Look with an `MDSDepthCompositePass` blurs the Far band (soft distance) and darkens the Near one (foreground silhouettes). Without a pipeline, `blur` softens the layer's pictures instead.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSDepthLayer`.

**Use it in your game:** Put a background's sprites under it and set `depth`: far 0.7, middle 0.35, a foreground -0.3.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `depth` | float (range) | `0.5` | 0: no fog (the gameplay layer). 1: as far as it gets. Below 0: in front of the gameplay. |
| `band` | Band | `Band.AUTO` | The MDS-SRP depth band it is drawn in. |
| `blur` | float (range) | `0.0` | Softens its pictures (0 sharp), for when there is no pipeline doing depth of field: blurs the pictures' own mipmaps (turn on Mipmaps in their import settings). |
| `max_fog` | float (range) | `0.7` | The most fog a layer at depth 1 gets. |
| `use_look_fog` | bool | `true` | Take the fog color from the running Look. Off (or no pipeline, and in the editor): use `fog_color`. |
| `fog_color` | Color | `Color(0.55, 0.70, 0.85)` | _(not documented)_ |
| `desaturate` | float (range) | `0.3` | How grey a layer at depth 1 gets (with a Look: its fog_desaturate). |
| `scroll_from_depth` | bool | `false` | Also sets `Parallax2D.scroll_scale` from the depth (1 - depth: far layers move slowly). |

### 216. `MDSWaterSurface`

**Is a:** `MDSWaterSurface` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_water_surface.gd`

Water an `MDSWaterPass` draws: the world mirrored in its surface, bent and tinted below it (deeper is darker; `clarity` is how far you see), a bright line along the surface that glows through bloom, ripples, and caustic light. The rectangle starts at the node: its top edge is the surface, `size` wide and deep.

Ripples: `splash` (or `splash_at` from anywhere) kicks the surface, which then settles (a row of springs). An `MDSSwimZone` splashes when the player goes in or out; rain or a falling rock can call it too. Without a pipeline Look with a water pass nothing draws: use `MDSWater` for water that works everywhere.

**Add it in Godot:** Scenes > Rendering > **Add water surface** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSWaterSurface`.

**Use it in your game:** A lake that mirrors the room, in a Look with an `MDSWaterPass`. Lay it over an `MDSSwimZone` and it splashes as the player goes in.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` | Vector2 | `Vector2(480, 160)` | Width and depth of the water (px). |
| `tint` | Color | `Color(0.55, 0.85, 0.95, 0.6)` | Color the water tints what is under it (alpha: how much). |
| `deep_color` | Color | `Color(0.03, 0.12, 0.22)` | Color far down, where you can't see through any more. |
| `clarity` | float (range) | `90.0` | How far down you see (px): deeper than this, mostly `deep_color`. |
| `reflection` | float (range) | `0.45` | How much the surface mirrors what is above it (0 not at all). |
| `refraction` | float (range) | `3.0` | How far what is below is bent (px). |
| `surface_glow` | float (range) | `1.6` | Brightness of the line along the surface (above 1 glows through bloom). |
| `surface_color` | Color | `Color(0.85, 0.97, 1.0)` | _(not documented)_ |
| `line_width` | float (range) | `1.5` | Thickness of the surface line (px). |
| `wave_height` | float (range) | `1.5` | Height of the always-moving swell (px). |
| `caustics` | float (range) | `0.35` | Caustic light under the surface (0 none). |
| **Ripples** | | | |
| `columns` | int (range) | `96` | Springs along the surface (more: finer ripples). |
| `stiffness` | float (range) | `120.0` | How hard each column springs back. |
| `damping` | float (range) | `2.5` | How quickly ripples die out (per second). |
| `spread` | float (range) | `0.25` | How much each column pulls on its neighbours (ripples travel). |
| `max_height` | float (range) | `14.0` | The tallest a ripple gets (px). |

### 217. `MDSDistortionMask`

**Is a:** `MDSDistortionMask` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_distortion_mask.gd`

Bends what is behind it through the running `MDSPipeline` (its `MDSDistortionPass`): heat rising over lava, water, or a shockwave ring (`pulse`). It draws a direction map on the distortion layer (visibility layer 3), so it is never seen itself; without a pipeline it draws nothing. In the editor it shows as an outline.

**Add it in Godot:** Scenes > Rendering > **Add distortion mask** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSDistortionMask`.

**Use it in your game:** Heat over lava, ripples on water, or a shockwave: call `pulse()` when a boss slams.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `mode` | Mode | `Mode.HEAT_HAZE` | _(not documented)_ |
| `size` | Vector2 | `Vector2(256, 256)` | The rectangle it covers, from its position (its top-left corner). A shockwave fills it from the middle. |
| `amount` | float (range) | `1.0` | _(not documented)_ |
| `frequency` | float (range) | `1.0` | Scale of the pattern: higher is finer. |
| `speed` | float (range) | `1.0` | _(not documented)_ |
| `edge_fade` | float (range) | `0.2` | Share of the rectangle its edges fade over. |
| `pulse_time` | float (range) | `0.6` | Shockwave: seconds a `pulse` takes to spread. |
| `pulse_on_ready` | bool | `false` | Shockwave: pulse when it enters the tree. |

### 218. `MDSDustMotes`

**Is a:** `MDSDustMotes` → `GPUParticles2D` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_dust_motes.gd`

Dust hanging in the air that only shows where light falls on it: motes drifting through a light shaft or around a lantern sparkle, the rest stay dark. Drawn on the Dust render layer (`MDSRenderLayers.DUST`), which an `MDSAtmospherePass` lights with the shafts and the light buffer; without one the motes aren't seen. Covers `area` around itself.

**Add it in Godot:** Scenes > Rendering > **Add dust motes** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSDustMotes`.

**Use it in your game:** Cover the light shafts of a room with its `area`, in a Look with an `MDSAtmospherePass`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `area` | Vector2 | `Vector2(640, 360)` | The box the motes drift in (px, centred on the node). |
| `mote_size` | float (range) | `1.6` | Size of a mote (px). |
| `drift` | Vector2 | `Vector2(4, -2)` | Which way they drift (px per second); each mote wanders around it. |
| `color` | Color | `Color(1.0, 0.95, 0.85)` | Color of a mote (the light it catches tints it too). |

### 219. `MDSScreenEffectsHooks`

**Is a:** `MDSScreenEffectsHooks` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_screen_effects_hooks.gd`

Plays `MDSScreenEffects` from the Gameplay Kit's events, without code: a red pulse when the player loses health, a heartbeat at low health, grey on death, an impact when a boss fight starts, a streak on a dash, a burst of light when an ability is gained, a short dip into the dark when the player walks into a darker room. Put one in the game scene (Scenes > Rendering > Add screen-effect hooks); it finds the game's `MDSGameplay` by itself. Needs a running `MDSPipeline` (a Look on the room).

**Add it in Godot:** Scenes > Rendering > **Add screen-effect hooks** in the MetDevSys panel, or Scene dock > **Add Child Node** > search `MDSScreenEffectsHooks`. One in the game scene is enough.

**Use it in your game:** Switch off the effects you don't want. For your own, call `MDSScreenEffects.of(self)` and its `flash()`, `impact()`, `set_desaturate()`...

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `gameplay` | MDSGameplay |  | The Gameplay Kit hub. Empty: the running game's. |
| `hurt_on_damage` | bool | `true` | A red vignette pulse when the player loses health, stronger for bigger hits. |
| `low_health_below` | float (range) | `0.34` | A heartbeat at the screen's edges at or under this share of health (0: never). |
| `grey_on_death` | bool | `true` | The picture drains to grey when the player dies (and comes back on the next life). |
| `impact_on_boss` | bool | `true` | A burst of color split when a boss fight starts. |
| `streak_on_dash` | bool | `true` | Motion blur along a dash or an air dash. |
| `burst_on_ability` | bool | `true` | A radial blur, a flash and a burst of light when an ability is gained. |
| `dip_on_darker_room` | bool | `true` | The picture dips darker for a moment on entering a darker room (eyes adjusting). |

### 220. `MDSLayerDef`

**Is a:** `MDSLayerDef` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_layer_def.gd`

One render layer of an `MDSPipelineAsset`: a SubViewport that shares the game's World2D and draws only the CanvasItems on its `cull_mask` (see `MDSRenderLayers`). Passes read it by `layer_name`: "world" is the picture, "emissive" feeds bloom and god rays, "distortion" bends the picture.

**Add it in Godot:** In a Look's `layers`: **Add Element** > **New MDSLayerDef**.

**Use it in your game:** The ready-made Looks have the layers they need. Add one only for a pass of your own.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `layer_name` | StringName | `&"world"` | The name passes look the layer up by. |
| `cull_mask` | int | `MDSRenderLayers.WORLD` | Which visibility layers it draws. |
| `transparent` | bool | `false` | Transparent background: true for masks (emissive, distortion). |
| `hdr` | bool | `true` | 16-bit linear color (values above 1 kept for bloom). Off for data masks like distortion, so an authored 0.5 grey stays 0.5. |

### 221. `MDSRenderPass`

**Is a:** `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/core/mds_render_pass.gd`

Base of every MDS-SRP effect. A pass lists its compute kernels (`_get_kernels`), whose shader files are loaded on the main thread (`prepare`) and made into pipelines on the render thread (`setup`). It makes its own textures when the screen size changes (`on_resize`) and records its GPU work each frame in `execute`, reading `MDSRenderContext.src` and writing `MDSRenderContext.dst`.

To add an effect: extend this, return {"kernel": "res://.../shader.glsl"} from `_get_kernels`, and call `dispatch` in `execute`. A pass that skips its work must still fill dst (`MDSRenderContext.copy`).

**Add it in Godot:** Not used by itself: use one of the passes below, or extend it.

**Use it in your game:** Switch a pass off with `enabled` to see what it does. To write one, see `rendering/README.md`, "Writing a pass".

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `enabled` | bool | `true` | Off: the pipeline skips it (the picture passes through unchanged). |

### 222. `MDSLightPass`

**Is a:** `MDSLightPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_light_pass.gd`

2D lighting: the world in the Look's ambient light (`MDSPipelineAsset.ambient_color` x `MDSPipelineAsset.ambient_level`: white at 1 is the art as painted; low in caves and at night) brightened by lights: `MDSLight`s (soft round lights, hundreds are cheap), shapes on the Light render layer (`MDSLightShape`, glowing things marked to light their surroundings), with shadows from occluders (render layer 8) for lights that ask for them. Glowing things stay bright in the dark. With depth bands, far layers get `far_light_share` of the light and the near foreground `near_light_share`.

Goes after an `MDSDepthCompositePass` (if any), before the HDR effects. Publishes the light buffer ("light_buffer") for rim light and lit fog.

Up to 256 lights (64 at Low quality, 128 at Medium): the buffer is cut into 16x16 tiles and each pixel only goes through the lights that reach its tile. At Ultra quality shadows are soft (`soft_shadow_size`) and take half again as many samples, and glowing things light what is around them (`bounce_light`).

**Normal mapping** (`normal_mapping`): sprites with an `MDSNormalMap` (or in the Look's `MDSPipelineAsset.normal_groups`) are lit on the side facing each light and darker on the far side. At Ultra the light buffer is then full size, for crisp shading.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSLightPass**.

**Use it in your game:** Needed for `MDSLight` to do anything. Lower the Look's `ambient_level` for a dark cave, then place lights.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `strength` | float (range) | `1.0` | How strongly lights light the world. |
| `far_light_share` | float (range) | `0.3` | Share of the light the far band gets (with bands). |
| `near_light_share` | float (range) | `0.0` | Share the near band gets (0: foreground silhouettes stay dark). |
| `resolution_scale` | float (range) | `0.5` | The light buffer's size, a share of the screen's (0.5: half, cheaper and softer). |
| `light_layer` | StringName | `&"light"` | Light shapes are drawn from this render layer. Empty: lights only (no extra layer). |
| `occluder_layer` | StringName | `&""` | Shadows: the occluder layer read. Empty: no shadows (and no extra layer). |
| `shadow_steps` | int (range) | `24` | Samples along each shadow ray at High quality (Medium: two thirds; Low: no shadows). |
| `max_shadowed` | int (range) | `8` | Lights that cast shadows, at most (the nearest the screen's middle). |
| `soft_shadow_size` | float (range) | `10.0` | At Ultra quality: how big lights are for soft shadows, in screen pixels (their shadows blur more the farther they fall from what casts them). 0: hard shadows at Ultra too. |
| `normal_mapping` | bool | `false` | Normal mapping: lights shade sprites by which way their surface faces (the Normal render layer, drawn by `MDSNormalMap`s). Off at Low quality. |
| `normal_layer` | StringName | `&"normal"` | The layer the facing is read from. |
| `light_height` | float (range) | `48.0` | How high lights hang over the picture, in screen pixels: low lights rake across surfaces (strong shading), high ones light them more evenly. |
| `normal_strength` | float (range) | `1.0` | How much the facing counts (0: not at all, 1: fully). |
| `bounce_light` | float (range) | `1.5` | At Ultra quality: how strongly glowing things (the emissive layer, blurred wide) light what is around them, like light bouncing off them. Not stopped by occluders. 0: off. |
| `bounce_spread` | float (range) | `2.0` | How far bounce light spreads (blur steps, in bounce texels of an eighth of the screen). |
| `tile_culling` | bool | `true` | Each tile of the buffer goes only through the lights that reach it. Off: every pixel goes through every light (slower, the same picture). |

### 223. `MDSRimLightPass`

**Is a:** `MDSRimLightPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_rim_light_pass.gd`

Rim light: a bright line along the edges of the player, enemies and NPCs (the Actor render layer, bit 9) on the side the light comes from, so characters stand out from painted backgrounds. The direction comes from the light buffer of an earlier `MDSLightPass` (lights to the left light the left edge) and `key_direction`; `backlight` adds a glow all round a character standing darker than what is behind it (against a bright sky).

The `MDSPipeline` puts the members of its `MDSPipeline.actor_groups` on the Actor layer. Goes after the light pass.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSRimLightPass**.

**Use it in your game:** Lifts characters off a busy background. The player, enemies and NPCs are tagged by themselves.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `width` | float (range) | `2.5` | Line width in screen pixels. |
| `intensity` | float (range) | `1.2` | _(not documented)_ |
| `color` | Color | `Color(1.0, 0.95, 0.85)` | Tints the rim (multiplies the lights' color). |
| `color_from_lights` | bool | `true` | The rim takes the color of the lights near it (else white, tinted). |
| `key_direction` | Vector2 | `Vector2(-0.7, -0.7)` | A light from a fixed direction (screen: x right, y down), like a low sun: (-1, -0.3) lights the left edges from a little above. |
| `key_strength` | float (range) | `0.35` | How strong the key light is (0: lights only). |
| `backlight` | float (range) | `0.8` | A glow all round a character darker than what is behind it. |
| `light_reach` | float (range) | `24.0` | How far apart the light buffer is read to find which way the light falls, in pixels. |
| `actor_layer` | StringName | `&"actor"` | The layer read: what gets a rim. |

### 224. `MDSBloomPass`

**Is a:** `MDSBloomPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_bloom_pass.gd`

Glow. With an emissive layer only what is on it glows (sprites on visibility layer 2, see `MDSRenderLayers`); without one (or with `mask_layer` empty) everything brighter than `threshold` does. Worked at half resolution: what glows, blurred, added on top. For a stronger glow give an emissive sprite a modulate above 1 (3, 3, 3): HDR layers keep it.

**Classic** blurs with Gaussians (the original look). **Wide** goes down a chain of smaller and smaller copies and back up: a soft, wide halo that stays steady as things move, for glowing forests and spirit light. Shares "bloom" (the glow) and "bloom_mips" (what glows, at half size and then smaller and smaller, largest first; Classic: the half-size glow only) with later passes (a lens flare, the atmosphere).

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSBloomPass**.

**Use it in your game:** The glow itself: raise `intensity` for more, and pick Wide in `mode` for a soft, dreamy halo.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `mode` | Mode | `Mode.CLASSIC` | Classic: Gaussian blur rounds. Wide: the mip chain (`scatter`, `mips`). |
| `mask_layer` | StringName | `&"emissive"` | The layer that says what glows. Empty: a brightness threshold instead. |
| `threshold` | float (range) | `1.0` | Without a mask: how bright a color must be to glow (1 = white). |
| `knee` | float (range) | `0.0` | Without a mask, Wide: how softly the threshold starts (0 a hard edge). |
| `clamp_max` | float (range) | `0.0` | No pixel glows brighter than this (stops single bright pixels flickering). 0: no limit. |
| `intensity` | float (range) | `1.2` | _(not documented)_ |
| `radius` | float (range) | `1.5` | Classic: how far the glow spreads. |
| `iterations` | int (range) | `2` | Classic: blur rounds, more is softer and wider. Low quality uses one. |
| `scatter` | float (range) | `0.7` | Wide: how far the glow spreads (0 tight round the light, 1 across the screen). |
| `mips` | int (range) | `6` | Wide: copies in the chain (each half the last); more reaches further. Low quality uses 4. |
| `anamorphic` | float (range) | `0.0` | Wide: streaks sideways like an anamorphic lens (0 none, 1 long streaks). |
| `tint` | Color | `Color.WHITE` | Color of the glow. |
| **Lens dirt** | | | |
| `lens_dirt` | Texture2D |  | A smudged-glass texture the glow lights up (screen-sized, mostly black). None: no dirt. |
| `dirt_intensity` | float (range) | `2.0` | _(not documented)_ |

### 225. `MDSGodRayPass`

**Is a:** `MDSGodRayPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_god_ray_pass.gd`

Light shafts through foliage: the emissive layer streaked away from lights. Up to four `MDSGodRaySource`s (a sun, lanterns) shine at once, each with its own color; a directional one is a sun off the screen. The near band (an `MDSDepthCompositePass` earlier in the Look) or an occluder layer blocks the light it covers, so foreground leaves cut the shafts. With no source, the pass does nothing. Shares "shafts" (the shafts alone) with later passes.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSGodRayPass**.

**Use it in your game:** Draws the shafts of every `MDSGodRaySource`.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `light_layer` | StringName | `&"emissive"` | The layer the light comes from. Empty: the picture's parts brighter than `threshold` (a bright sky shining through foliage: the leaves block it). |
| `threshold` | float (range) | `0.8` | With no light layer: how bright a color must be to shine. |
| `density` | float (range) | `0.9` | How far the streaks reach (1: to the light). |
| `decay` | float (range) | `0.96` | How quickly they fade along their length. |
| `weight` | float (range) | `0.035` | _(not documented)_ |
| `intensity` | float (range) | `1.0` | _(not documented)_ |
| `tint` | Color | `Color(1.0, 0.95, 0.85)` | _(not documented)_ |
| `samples` | int (range) | `48` | Samples along each streak at High quality (Medium: two thirds, Low: a third). |
| `occlusion` | float (range) | `1.0` | How much the foreground blocks the light (0 not at all, 1 fully). |
| `occluder` | StringName | `&"band_near"` | What blocks the light: a shared texture ("band_near", from a depth composite pass) or a render layer's name. Empty: nothing. |

### 226. `MDSAtmospherePass`

**Is a:** `MDSAtmospherePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_atmosphere_pass.gd`

The air between the camera and the world: height fog that lies low and thins upward, drifts with the wind and glows around lights (it catches the bloom and the light buffer), a painted sky gradient over the picture, and dust that shows only where light falls (`MDSDustMotes`). Put it after the bloom and light shafts, before the grade. Every field blends in a Look volume (misty marsh: fog_density 0.6; clear peak: 0).

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSAtmospherePass**.

**Use it in your game:** Low fog, a sky gradient and lit dust. Change `fog_density` in an `MDSLookVolume` for a misty hollow.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| **Height fog** | | | |
| `fog_density` | float (range) | `0.25` | How thick the fog is at its densest (0 none, 1 opaque). |
| `fog_height` | float | `0.0` | World y of the fog's top: below it the fog is at full density, above it thins. |
| `fog_falloff` | float (range) | `200.0` | How fast it thins above `fog_height` (px; larger: taller fog). |
| `fog_color_low` | Color | `Color(0.55, 0.62, 0.68)` | Fog color at the bottom and at the top (two falloffs above `fog_height`). |
| `fog_color_high` | Color | `Color(0.72, 0.80, 0.86)` | _(not documented)_ |
| `fog_noise` | float (range) | `0.5` | Drifting mist: how much the noise thins and thickens the fog (0 even). |
| `noise_scale` | float (range) | `0.006` | Size of the mist's clumps (smaller: bigger clumps). |
| `fog_wind` | Vector2 | `Vector2(18, 0)` | How fast the mist drifts (px per second). |
| `scatter` | float (range) | `0.6` | The fog lit by what glows and the lights around it (0 not at all). |
| `light_scatter` | float (range) | `0.5` | How much of the light buffer's light the fog catches, against the glow's. |
| `far_boost` | float (range) | `1.0` | Fog over the far band, extra (1: twice as thick). Needs an `MDSDepthCompositePass`. |
| `near_clear` | float (range) | `0.8` | Fog cleared over the near band (1: none in the foreground). |
| **Sky gradient** | | | |
| `sky_top` | Color | `Color(0.82, 0.88, 1.0)` | Top, middle and bottom of a screen-high color ramp. |
| `sky_mid` | Color | `Color(1.0, 1.0, 1.0)` | _(not documented)_ |
| `sky_bottom` | Color | `Color(1.0, 0.92, 0.82)` | _(not documented)_ |
| `sky_multiply` | float (range) | `0.0` | How much the picture is multiplied by the ramp (0 not at all). |
| `sky_add` | float (range) | `0.0` | How much of the ramp is added (a glow over the whole picture). |
| **Dust** | | | |
| `dust_layer` | StringName | `&"dust"` | The layer of dust motes (`MDSRenderLayers.DUST`). Empty: no dust. |
| `dust_gain` | float (range) | `1.5` | How bright dust in light is. |
| `dust_base` | float (range) | `0.02` | How much dust shows with no light on it. |
| `glow_mip` | int (range) | `3` | Which copy of the bloom chain lights the fog (larger: wider haloes). |

### 227. `MDSDepthCompositePass`

**Is a:** `MDSDepthCompositePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_depth_composite_pass.gd`

Depth of field for a layered 2D world. The far background (render layer Far, bit 5) and the foreground in front of the gameplay (Near, bit 6) are drawn apart from the world, blurred, and put back together back to front: soft, hazy distance; sharp gameplay; dark, out-of-focus foreground framing. Put `MDSDepthLayer`s and parallax layers in a band (their Band setting, or Scenes > Rendering > Selection: far / near band). The first pass of a Look.

A Look with this pass draws the bands apart; a Look without it draws them as part of the world.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSDepthCompositePass**. Put it first.

**Use it in your game:** Mark the background with **Selection: far band** and the foreground with **Selection: near band**.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| **Far band** | | | |
| `far_blur` | float (range) | `6.0` | Blur of the distance, in screen pixels (0: sharp). |
| `far_fog` | float (range) | `0.15` | How much the distance fades into the Look's fog color, on top of each layer's own fog. |
| `far_desaturate` | float (range) | `0.15` | How grey the distance turns. |
| **Near band** | | | |
| `near_blur` | float (range) | `10.0` | Blur of the foreground, in screen pixels. |
| `near_silhouette` | float (range) | `0.6` | How far the foreground darkens toward `silhouette_color` (1: a flat silhouette). |
| `silhouette_color` | Color | `Color(0.02, 0.025, 0.035)` | _(not documented)_ |
| `near_desaturate` | float (range) | `0.3` | _(not documented)_ |
| **Focus** | | | |
| `focus_follows_zoom` | bool | `false` | Blur grows as the camera zooms in (a close-up has a shallower focus). |

### 228. `MDSWaterPass`

**Is a:** `MDSWaterPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_water_pass.gd`

Draws the `MDSWaterSurface`s on the screen (up to `MDSWaterSurface.MAX`): reflection, refraction, depth tint, caustics, ripples and a glowing surface line. Goes after the distortion pass and before the bloom (so the line glows). Without surfaces it does nothing.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSWaterPass**.

**Use it in your game:** Needed for `MDSWaterSurface` to show.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `reflection` | float (range) | `1.0` | Scales every surface's reflection (0: none in this Look). |
| `caustics` | float (range) | `1.0` | Scales every surface's caustics. |
| `surface_glow` | float (range) | `1.0` | Scales every surface's line glow. |

### 229. `MDSDistortionPass`

**Is a:** `MDSDistortionPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_distortion_pass.gd`

Bends the picture by the distortion layer (heat haze, water, shockwaves): sprites on visibility layer 3 draw a direction map there (red and green: the x and y offset, 0.5 none; alpha: the strength). `MDSDistortionMask` draws one for you. The layer must be LDR (hdr off) so 0.5 stays 0.5. Put it first, so glow and rays aren't bent twice. Off at Low quality.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSDistortionPass**. Put it before the bloom.

**Use it in your game:** Needed for `MDSDistortionMask` to bend anything.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `mask_layer` | StringName | `&"distortion"` | _(not documented)_ |
| `strength` | float (range) | `0.02` | How far a full offset moves the picture, as a share of the screen. |
| `aberration` | float (range) | `0.0` | Splits the colors along the bend (0 none): a glassy, underwater edge. |

### 230. `MDSExposurePass`

**Is a:** `MDSExposurePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_exposure_pass.gd`

Eye adaptation: measures how bright the picture is (the centre counts most) and brings the exposure toward `key` over time, like eyes getting used to a dark cave or the light outside. The picture is unchanged here: the `MDSGradePass` after it multiplies its own exposure by the adapted one (its `MDSGradePass.auto_exposure`). Shares "exposure" (1 x 1; r = the multiplier).

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSExposurePass**. Put it before the grade.

**Use it in your game:** The screen adjusts when the player walks from a cave into daylight.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `key` | float (range) | `0.18` | The average brightness it aims for (0.18 photographic middle grey; higher: brighter). |
| `compensation` | float (range) | `0.0` | Added to the measured exposure, in stops (+1: twice as bright). |
| `min_ev` | float (range) | `-1.0` | The darkest it adapts to, in stops (-1: half the light at most). |
| `max_ev` | float (range) | `1.5` | The brightest, in stops (1.5: 2.8 times at most). Keep it low to keep dark places dark. |
| `speed_up` | float (range) | `1.0` | How fast it brightens going into the dark (per second; eyes are slow at this). |
| `speed_down` | float (range) | `3.0` | How fast it darkens going into the light. |
| `center_weight` | float (range) | `0.5` | How much the centre of the screen counts over the edges (0 all the same). |
| `reset_on_room_change` | bool | `false` | Starts again from the new room's own exposure when the player changes room (no slow fade across a door). `MDSPipeline.room_changed` calls `reset_adaptation`. |

### 231. `MDSLensFlarePass`

**Is a:** `MDSLensFlarePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_lens_flare_pass.gd`

Lens flare: ghosts of what glows mirrored through the screen's centre, and a halo ring, with colored fringes. Reads the glow an `MDSBloomPass` before it shares ("bloom_mips"; a Wide bloom gives the softest ghosts); without one it does nothing. Off at Low quality.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSLensFlarePass**. Put it after the bloom.

**Use it in your game:** A little goes a long way: use it for one bright sun or crystal.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `intensity` | float (range) | `0.15` | How bright the flare is (keep it small: 0.05 to 0.3). |
| `ghosts` | int (range) | `4` | Ghosts along the line through the centre. |
| `spacing` | float (range) | `0.35` | How far apart the ghosts are. |
| `halo_width` | float (range) | `0.45` | Radius of the halo ring (0.5: half the screen). |
| `halo` | float (range) | `0.5` | How bright the halo is, against the ghosts. |
| `chromatic` | float (range) | `0.006` | Color split at the ghosts' edges. |
| `tint` | Color | `Color(1.0, 0.9, 0.8)` | _(not documented)_ |
| `mip` | int (range) | `2` | Which copy of the bloom chain to mirror (larger: blurrier ghosts). |

### 232. `MDSGradePass`

**Is a:** `MDSGradePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_grade_pass.gd`

Color grading, the film look: tonemapping, exposure, contrast, saturation, tint, a vignette, a color lookup table (LUT), film grain and lens color split. Put it after the other effects (only display-space passes like pixelate, posterize and CRT go after it): it turns the linear HDR picture into the screen's sRGB.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSGradePass**. Put it after the other effects.

**Use it in your game:** The mood of the whole Look: `tint`, `contrast`, `saturation`, a vignette, or a `lut` graded in an image editor.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `exposure` | float (range) | `1.0` | _(not documented)_ |
| `contrast` | float (range) | `1.05` | _(not documented)_ |
| `tint` | Color | `Color(1.0, 0.98, 0.95)` | _(not documented)_ |
| `saturation` | float (range) | `1.1` | _(not documented)_ |
| `vignette` | float (range) | `0.35` | _(not documented)_ |
| `vignette_softness` | float (range) | `0.3` | _(not documented)_ |
| `convert_to_srgb` | bool | `true` | Convert to sRGB at the end. Only applies when the world layer is HDR (linear); an LDR world is already sRGB. Too dark or washed out: toggle it. |
| `tonemap` | Tonemap | `Tonemap.SOFT_HIGHLIGHTS` | How HDR values above 1 (glows) come back into the screen's range. Soft highlights: colors under 0.6 untouched, brighter ones roll off smoothly (keeps the art's darks). ACES: the film curve, more contrast, darker shadows. Only applies when the world layer is HDR. |
| **Color lookup (LUT)** | | | |
| `lut` | Texture2D |  | A color lookup table, the way artists grade in Photoshop, Krita or GIMP: a strip of N tiles of N x N pixels (256 x 16, 1024 x 32, 4096 x 64). Grade a screenshot with rendering/luts/lut_neutral_32.png pasted in, crop the LUT back out, and use it here. Ready-made ones are in rendering/luts/. Applied after the other grading. |
| `lut_strength` | float (range) | `1.0` | How much of the LUT's grade shows (0 none, 1 all of it). |
| `lut_b` | Texture2D |  | A second LUT blended over the first by `lut_mix`: what a Look volume sets while it blends one grade into another (a LUT itself can't be blended by halves). |
| `lut_mix` | float (range) | `0.0` | How much of `lut_b` shows (0 none, 1 all of it). |
| **Exposure** | | | |
| `auto_exposure` | bool | `true` | Multiply by the adapted exposure an `MDSExposurePass` earlier in the Look measures (eyes getting used to the dark). Without one, nothing changes. |
| **Film** | | | |
| `grain` | float (range) | `0.0` | Film grain: moving noise, strongest in the mid-tones (0 none; 0.05 subtle, 0.15 old film). |
| `aberration` | float (range) | `0.0` | Lens color split at the screen's edges (0 none; 0.5 a cheap lens, 2 a broken one). |

### 233. `MDSOutlinePass`

**Is a:** `MDSOutlinePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_outline_pass.gd`

Draws a line around everything on the outline render layer (bit 4): the player, enemies and pickups stand out from busy backgrounds, a storybook or cel-shaded look. Mark them with Scenes > Rendering > Selection: outlined (or `MDSRenderLayers.mark_outline`). The Look gets the outline layer by itself. Goes after the grade pass, so the color is exact.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSOutlinePass**. Put it after the grade.

**Use it in your game:** Mark what gets a line with Scenes > Rendering > **Selection: outlined**.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `mask_layer` | StringName | `&"outline"` | The layer read: what the line goes around ("actor": the player, enemies and NPCs the pipeline puts on the Actor layer, the same as rim light). |
| `color` | Color | `Color(0.05, 0.04, 0.06)` | _(not documented)_ |
| `width` | float (range) | `2.0` | Line width in screen pixels. |
| `softness` | float (range) | `0.3` | Soft edge (0 a hard line, 1 soft). |

### 234. `MDSPixelatePass`

**Is a:** `MDSPixelatePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_pixelate_pass.gd`

Shows the finished picture in big square pixels: a low-resolution look over any art, or a retro filter. Goes after the grade pass. With a `MDSPosterizePass` after it, set that one's dither cell to the same size.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSPixelatePass**. Put it after the grade.

**Use it in your game:** A retro look over any art.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `pixel_size` | int (range) | `3` | The size of a pixel on screen, in screen pixels (1: off). |

### 235. `MDSPosterizePass`

**Is a:** `MDSPosterizePass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_posterize_pass.gd`

Fewer colors: each channel cut to `levels` steps, or every pixel turned into the nearest color of a `palette`, with ordered dithering between colors. A handheld console's greens, a 16-color computer, a comic's flat inks. Goes after the grade pass.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSPosterizePass**. Put it after the grade.

**Use it in your game:** Set `levels`, or give it a `palette` picture.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `levels` | int (range) | `6` | Steps per color channel when there is no palette (2-32). |
| `palette` | Texture2D |  | A row of colors to use (an image W x 1, up to 64 colors; rendering/palettes/ has some). Empty: `levels` steps per channel. |
| `dither` | float (range) | `0.5` | Ordered dithering between colors (0 none, 1 full): smooth gradients with few colors. |
| `dither_cell` | int (range) | `1` | Dither cell size in screen pixels: the pixel size of an `MDSPixelatePass` before it. |
| `strength` | float (range) | `1.0` | How much of the effect shows (0 none, 1 all). |

### 236. `MDSCRTPass`

**Is a:** `MDSCRTPass` → `MDSRenderPass` → `Resource` · **File:** `addons/MetroidvaniaDeveloperSystem/rendering/passes/mds_crt_pass.gd`

An old TV: a curved screen, scanlines, a phosphor mask, darker corners and a faint flicker. Goes after the grade pass (and after a pixelate or posterize pass). Flicker and mask are off at Low quality.

**Add it in Godot:** In a Look (`MDSPipelineAsset`): `passes` > **Add Element** > **New MDSCRTPass**. Put it last.

**Use it in your game:** Offer players a way to turn it off.

**Inspector properties** (plus those of `MDSRenderPass`):

| Property | Type | Default | What it does |
|---|---|---|---|
| `curvature` | float (range) | `0.08` | How much the screen bulges (0 flat, 0.1 gentle, 0.3 a fishbowl). |
| `scanlines` | float (range) | `0.45` | How dark the gaps between scanlines are (0 none, 1 black). |
| `line_height` | float (range) | `3.0` | Scanline height in screen pixels (match an MDSPixelatePass's pixel size for one line a pixel). |
| `phosphor_mask` | float (range) | `0.25` | The red, green and blue stripes of the screen (0 none, 1 strong). |
| `vignette` | float (range) | `0.5` | Darker corners. |
| `flicker` | float (range) | `0.3` | A faint, fast brightness flicker (0 none). |
| `brightness` | float (range) | `1.2` | Brightens the picture to make up for the dark lines. |

## 12. MDS 2.5D: the game drawn in 3D

A second, optional add-on (`addons/MDS25D/`, enable **MDS 2.5D** in Project Settings > Plugins). The game still plays in 2D; these draw it in 3D. The full guide is `addons/MDS25D/README.md`, and `examples/mds25d_demo/game.tscn` shows it.

### 237. `MDS25DView`

**Is a:** `MDS25DView` → `Node` · **File:** `addons/MDS25D/nodes/mds25d_view.gd`

Shows an MDS game in 2.5D: the 2D game runs as it always does (movement, collision, combat, rooms, gates, the room camera), and a 3D world is drawn under it, seen through a camera that follows the 2D camera exactly (`MDS25DCamera`): in perspective, or orthographic with a tilt (`projection`, `tilt`).

Add it to the game scene, under the `MDSWorldGame` (or turn on **2.5D view** in the world's settings: `view_25d`, and the MDS 2.5D add-on adds one). For every room it shows:

- the room's own 3D scene, when the world names one (`scene_3d` on the room), placed where the room is, with its origin on the room's origin and z = 0 on the play plane;
- otherwise the room built in 3D from its 2D collision (`MDS25DRoomBuilder`, `room_style`). The flat ground, the 2D backgrounds and MDS's drawn 2.5D are hidden while the 3D shows (the physics stays). Characters get a 3D look from an `MDS25DModel` under them; with `auto_models` the player, enemies and bosses get a built-in one until they have one. Pickups, doors, switches, benches and the like get an `MDS25DObject` (`auto_objects`), `MDS25DProp`s in a room are shown in 3D, MDS's 2D lights light the 3D too (`lights_3d`), hit particles and dust fly in 3D (`effects_3d`), MDS's water and waterfalls stand in 3D (`water_3d`), machine props turn (`MDS25DProp.spin`), the animations made in a room's own 3D scene play (`room_animations`, `animations`), hazards show in 3D, an animated 3D background stands behind each room (`background_3d`), the rooms next door are readied ahead so a room change doesn't stop (`preload_rooms`, `transition_time`), and a room's `MDS25DPath` bends its play plane in 3D. `art_style` gives it all one look (toon bands and an outline).

With MDS-SRP running (`MDSPipeline`), the 3D world is drawn inside the pipeline's world layer, so the Look's glow, fog, light shafts and colour grading cover the 3D rooms too.

**Add it in Godot:** Enable **MDS 2.5D** in Project Settings > Plugins and turn on `view_25d` in the world's settings, or **Add Child Node** under the `MDSWorldGame` > search `MDS25DView`.

**Use it in your game:** The one node that turns the game 3D. Rooms are built from their collision until you give them a 3D scene (Inspect tab > **Scene 3D**). Set `projection` and `tilt` for the camera, `room_style` and `art_style` for the look.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `game` | MDSWorldGame |  | The game shown. Empty: the parent, else the running `MDSWorldGame`. |
| `pixels_per_metre` |  | `MDS25DSpace.DEFAULT_PPM` | Pixels in one metre: how big the 2D world is in 3D. 64 makes a 64 px tile one metre. |
| `projection` | ViewProjection | `ViewProjection.PERSPECTIVE` | PERSPECTIVE: things behind the play plane move slower as the view scrolls (`view_angle`). ORTHOGRAPHIC: no perspective; everything moves together, and `tilt` shows the tops. |
| `view_angle` | float (range) | `30.0` | The camera's perspective, top to bottom (degrees): small is flat, large is deep. |
| `tilt` | float (range) | `0.0` | With ORTHOGRAPHIC: how far the camera looks down (degrees; 0 straight on). The 3D world is stretched up to match (`MDS25DMapping`), so the play plane still lines up with the 2D game. |
| `art_style` | MDS25DArtStyle |  | One look for all the 3D: toon bands of light and an outline. Empty: Godot's own shading. |
| `room_style` | MDS25DRoomStyle |  | How rooms without a 3D scene are built. A room, its area or the world can have its own (the value `room_style_3d`). |
| `hide_2d_ground` | bool | `true` | Hide the room's flat ground (it still collides). |
| `hide_2d_backgrounds` | bool | `true` | Hide the 2D backgrounds (parallax, animated backgrounds, backdrops): they would be drawn over the 3D world. The room's animated background comes back in 3D as the far sky of `background_3d`. |
| `auto_models` | PackedStringArray | `["player", "enemy", "boss"]` | Bodies in these groups get an `MDS25DModel` (the built-in figure) if they have none. |
| `enemy_models` | Dictionary | `{}` | 3D scenes for enemies and bosses: a class name ("MDSBoss"), a group, a script path or a node name -> a PackedScene (or its path). The first that fits wins; others get the built-in creature. |
| `auto_objects` | bool | `true` | Gameplay objects (`MDS25DObject`) get a 3D look by themselves. |
| `object_models` | Dictionary | `{}` | 3D scenes for objects: a kind (`MDS25DObject.KINDS`), a class name or a script path -> a PackedScene (or its path). |
| `draw_distance` | float (range) | `0.0` | Things further than this from the camera are not drawn (m; 0: everything is drawn). |
| **Light** | | | |
| `sun` | bool | `true` | A sun with shadows. Off: light the 3D world yourself. |
| `sun_color` | Color | `Color(1.0, 0.95, 0.85)` | _(not documented)_ |
| `sun_energy` | float (range) | `1.1` | _(not documented)_ |
| `sun_angles` | Vector2 | `Vector2(50.0, -35.0)` | Where the sun shines from: degrees down from level, and degrees from straight behind the camera toward the right. |
| `environment` | Environment |  | The world's look (sky, ambient light, fog, glow). Empty: a plain one, unless the scene already has a WorldEnvironment. |
| `lights_3d` | bool | `true` | MDS's 2D lights (`MDSLight`) light the 3D world too (`MDS25DLights`). |
| `light_depth` | float (range) | `1.2` | How far in front of the play plane the 3D lights stand (m). |
| `light_energy_scale` | float (range) | `1.5` | How strong the 3D lights are, compared with the 2D ones. |
| **Effects** | | | |
| `effects_3d` | bool | `true` | Hit particles fly in 3D, and the player throws up dust (`MDS25DEffects`). |
| **Water** | | | |
| `water_3d` | bool | `true` | MDS's 2D water (`MDSWater`, `MDSWaterfall`, `MDSHotWaterfall`) stands in 3D too (`MDS25DWater`); its 2D drawing hides while the 3D shows (swimming and pushes still work). |
| `water_depth_back` | float (range) | `-1.0` | How far a pool reaches behind the play plane (m; below 0: the room style's `MDS25DRoomStyle.depth_back`). |
| `water_depth_front` | float (range) | `-1.0` | How far a pool reaches in front of the play plane (m; below 0: the room style's `MDS25DRoomStyle.depth_front`). |
| `waterfall_depth` | float (range) | `-0.4` | How far a waterfall stands from the play plane (m; - behind). A fall set to BACKGROUND or FOREGROUND, or with the metadata `mds25d_depth`, stands where that says. |
| **Background** | | | |
| `background_3d` | bool | `true` | An animated 3D background behind every room (`MDS25DBackground`): the room's own animated background (its `background`, as MDS draws it in 2D) as a far sky, silhouette layers in the haze between (hills, trees, kelp, spires, crystals, pines, mushrooms, ruins) that sway and glow, light shafts, and particles in the air (leaves, bubbles, embers, snow, rain, spores). |
| `background_preset` | String (enum) | `"auto"` | The preset: auto picks it from the room's 2D background (`MDS25DBackground.preset_for_style`; a room without one has none, and keeps its plain back wall). A room, its area or the world can set their own with the value `ROOM_BACKGROUND_KEY`. One of: `auto`, `none`, `hills`, `forest`, `water`, `embers`, `crystals`, `snow`, `storm`, `spores`, `ruins`, `sky`. |
| `background_sky` | bool | `true` | Shows the room's 2D animated background as the far sky (off: a plain gradient sky). |
| `background_replaces_wall` | bool | `true` | A room with a 3D background has no plain back wall (`MDS25DRoomStyle.back_wall`), so the background shows behind it. |
| `background_depth` | float (range) | `40.0` | How far behind the play plane the sky is (m). |
| **Room changes** | | | |
| `preload_rooms` | bool | `true` | Readies the 3D of the rooms the current room's gates lead to while the player is still here: a room's own 3D scene is loaded in the background and put in the 3D world unseen, so its shaders and textures are ready on the graphics card; going through the gate then shows the room at once, with no stop. (The game loads their 2D scenes ahead too: `MDSWorldGame.preload_gate_rooms`.) The built-in 3D bodies of their enemies (`MDS25DCreature`) are made ahead as well, one room a frame once the room change is over, and enemies alike share them. |
| `transition_time` | float (range) | `0.2` | How long a room change takes (s), out and back in together: the fade to black and back, or a slide or blend of the camera. 0: the game's own (`MDSRoomCamera.transition_time`). |
| **Animations** | | | |
| `room_animations` | bool | `true` | Plays the animations made in a room's own 3D scene (a .glb's clips from Blender: a turning wheel, swaying plants) as the room loads, as its `ROOM_ANIM_KEY` value says, and those in props' scenes. Off: they stand still until game code plays them (`animations`). |
| `animation_speed` | float (range) | `1.0` | How fast every room's animations and turning props play (1 as made, 0.5 half speed). |
| `animations_paused` | bool | `false` | Holds every room's animations and turning props where they are. |

### 238. `MDS25DModel`

**Is a:** `MDS25DModel` → `Node` · **File:** `addons/MDS25D/nodes/mds25d_model.gd`

A 3D look for a 2D character. Add it under an `MDSPlayer`, an `MDSEnemy` or any 2D body: every frame, right before drawing, its 3D model stands where the body stands (feet on the play plane), turns to the body's facing, and plays the animation of the body's state. The 2D body still does all of the moving, colliding and fighting.

`model` is any 3D scene (a .glb or .gltf import, or a scene of your own) with an AnimationPlayer; `animations` maps MDS states (Idle, Run, Jump, Fall, WallSlide, Dash, LedgeGrab, Attack...) to its animation names, and a state left out plays one of the same name if the model has it. Without a model it shows a simple jointed figure posed from the state (an enemy shows the built-in 3D creature of its look, `MDS25DCreature`), so a game is playable in 2.5D before any 3D art exists.

Names are found loosely, as `MDS25DModelCheck` finds them: any case, and a name that starts or ends with the state ("run_loop", "Armature|Idle") plays for it.

Attacks: with an `MDSAttackController` on the body (the player's), each attack plays the animation named for its id in `animations` (else "Attack"), sped up or slowed so its `hit` marker lands as the hitbox comes out (`MDS25DAttackTiming`); the built-in figure swings in time with the attack's frames.

Fight moves: an enemy or boss fighting with moves (`MDSMove`, set in the Fight editor) tells each move it starts (`MDSEnemy.move_started`). Its animation (`MDSMove.animation`, else the move's kind: "strike", "dash", "beam"...), mapped in `animations` or found by name, plays for as long as the move runs, sped up or slowed so its hit marker lands with the move's blow (its windup or telegraph). A move the model has no animation for keeps the state's. A knight or boss creature swings in time with it. `attachments` hang things from the model's bones or the figure's hands (a sword, a lantern).

**Add it in Godot:** **Add Child Node** under the player, an enemy or a boss > search `MDS25DModel`.

**Use it in your game:** Set `model` to a `.glb`, then match its animations to the character's states under **Animation map**. Until then a built-in figure or creature stands in.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `model` | PackedScene |  | The 3D scene shown. Empty: the built-in figure. |
| `animations` | Dictionary | `{}` | State -> animation of the model's AnimationPlayer (state names as the body's state machine has them). With a model, the inspector's **Animation map** lists each movement state with a dropdown of the model's own animations (those embedded in its .fbx, .glb, .gltf or .blend) to pick from. |
| `loop_moves` | bool | `true` | A movement state's animation (Idle, Run, Fall, WallSlide...) plays again from its start when it ends, even when the model's file doesn't mark it to loop (most exports don't). |
| `animation_fps` | int (range) | `0` | Frames a second the model's animation is shown at: 0 moves it smoothly every frame drawn; 8 to 12 holds each pose for a moment, as hand-drawn animation does. The built-in figure follows it too. |
| `animation_fps_by_state` | Dictionary | `{}` | A state's own frames a second (state name -> fps; "Attack" for every attack), over `animation_fps` while that state shows. A state left out, or at 0, uses `animation_fps`. The inspector's **Animation map** sets it, beside each state's animation. |
| `animation_speed` | float (range) | `1.0` | How fast the model's animations play (1: as made, 0.5: half as fast). |
| `height` | float | `0.0` | How tall the model is drawn (px). 0: the height of the body's collision shape. |
| `offset` | Vector2 | `Vector2.ZERO` | Moves the model (px, facing right) from the feet of the body. |
| `depth` | float | `0.0` | How far in front of (+) or behind (-) the play plane it stands (m). |
| `turn_time` | float (range) | `0.12` | Seconds to turn around when the body's facing changes. |
| `hide_2d_visual` | bool | `true` | Hides the body's 2D drawing (its Visual) while the model shows. |
| `model_faces_right` | bool | `true` | Off: the model art faces left (-x) in its own scene. |
| `attachments` | Array[MDS25DAttachment] | `[]` | Things held or worn (a sword, a shield, a lantern), each hanging from a bone or a figure's point. |
| **Built-in figure** | | | |
| `color` | Color | `Color("#d9a441")` | _(not documented)_ |
| `limb_color` | Color | `Color("#8a5a2b")` | _(not documented)_ |
| `glow` | bool | `false` | Makes the figure (or the model's meshes) glow with MDS-SRP's glow, when it runs over 3D. |
| `glow_color` | Color | `Color(1.0, 0.85, 0.5)` | _(not documented)_ |
| `glow_energy` | float (range) | `2.0` | _(not documented)_ |

### 239. `MDS25DAttachment`

**Is a:** `MDS25DAttachment` → `Resource` · **File:** `addons/MDS25D/core/mds25d_attachment.gd`

Something held or worn by an `MDS25DModel`: a sword in the hand, a lantern on the hip, a hat. It hangs from a point of the model: a bone of the model's skeleton (by name), or, on the built-in figure, one of `MDS25DFigure.POINTS` (hand_r, hand_l, head, torso, hips, foot_r, foot_l). It can show only in some states (a sword drawn only while attacking).

**Add it in Godot:** In an `MDS25DModel`'s `attachments`: **Add Element** > **New MDS25DAttachment**.

**Use it in your game:** A sword in the hand: set `scene` or a built-in `shape`, the `point` it hangs from, and `states` to show it only in some.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `scene` | PackedScene |  | The 3D scene held. Empty: a built-in `shape`. |
| `shape` | String (enum) | `"sword"` | The built-in shape when there is no scene. One of: `sword`, `spear`, `shield`, `lantern`, `hat`, `orb`. |
| `point` | String | `"hand_r"` | The bone, or the figure's point, it hangs from. |
| `offset` | Vector3 | `Vector3.ZERO` | Moves and turns it from that point (m, degrees), and sizes it. |
| `rotation_degrees` | Vector3 | `Vector3.ZERO` | _(not documented)_ |
| `scale` | float (range) | `1.0` | _(not documented)_ |
| `states` | PackedStringArray | `[]` | Shows only in these states (empty: always). |
| `color` | Color | `Color(0.75, 0.78, 0.82)` | Its color (the built-in shapes). |
| `glow` | bool | `false` | Glows (MDS-SRP's glow), like a lit lantern or a magic blade. |
| `glow_color` | Color | `Color(1.0, 0.85, 0.5)` | _(not documented)_ |

### 240. `MDS25DObject`

**Is a:** `MDS25DObject` → `Node` · **File:** `addons/MDS25D/nodes/mds25d_object.gd`

A 3D look for an MDS gameplay object, under it: pickups (a spinning gem, a coin, a heart, a glowing orb for an ability), benches, checkpoints, map boards, switches, doors, arena bars, barriers, breakable walls, NPCs, lore tablets, bars and ropes to swing on, run walls, rising ground, platforms that move, crumble or come and go, the thrown blade and the player's shadow. The 2D object still does everything (it is collected, sat on, opened, broken); this only follows it every frame, shows its state (a door opening, a switch thrown) and hides its 2D drawing. `MDS25DView` gives one to every object it knows (`kind_of`) unless `MDS25DView.auto_objects` is off; add your own to set a `scene`.

In a room with a 3D scene of its own (`scene_3d`) the object can be made there: give it an `MDS25DObject` whose `part` names that part. It moves as the object moves (a platform), or stretches with it (`MDSRisingGround`: the part as made is the ground at its highest, its origin on its bottom). Kind `none` gives an object no look at all: the room's scene shows it.

What swings out of the play plane (an `MDSPendulum` in DEPTH) is drawn out there, leaning as it swings. Its shadow on the floor (`floor_shadow`) grows as it comes, and it is see-through while it hangs between the camera and the player (`covering_alpha`), but not while they ride on it.

**Add it in Godot:** **Add Child Node** under a pickup, a door, a switch... > search `MDS25DObject`. Without one the view adds its own.

**Use it in your game:** Set `scene` for a model of your own, or `part` when the object is made in the room's 3D scene.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `scene` | PackedScene |  | A 3D scene to show. Empty: the built-in shape of `kind` (or `MDS25DView.object_models`). |
| `kind` | String (enum) | `"auto"` | The built-in shape. auto: picked from the object's class (`kind_of`). One of: `auto`, `ability`, `health`, `coin`, `gem`, `bench`, `checkpoint`, `map_station`, `switch`, `door`, `bars`, `barrier`, `breakable`, `npc`, `tablet`, `swing`, `run_wall`, `blade`, `shadow`, `hazard`, `rising_ground`, `current`, `wind`, `platform`, `none`. |
| `part` | String | `""` | The part of the room's own 3D scene that is this object, by node name (`*` for any ending, for several), instead of a shape of its own. |
| `depth` | float (range) | `0.0` | How far in front of (+) or behind (-) the play plane it stands (m). |
| `hide_2d` | bool | `true` | Hides the object's 2D drawing while the 3D shows. |
| **In depth** | | | |
| `floor_shadow` | float (range) | `0.0` | How wide its soft shadow is on the floor under it (m; 0: none), when it moves out of the play plane. |
| `floor_edges` | Vector2 | `Vector2(-3, 1.4)` | Where that floor ends, away from the camera (x, m) and toward it (y): the shadow stays on it. |
| `covering_alpha` | float (range) | `0.38` | How much of it shows while it is between the camera and the player (1: all of it). |

### 241. `MDS25DProp`

**Is a:** `MDS25DProp` → `Node2D` · **File:** `addons/MDS25D/nodes/mds25d_prop.gd`

A 3D prop placed in a 2D room: a tree, a rock, a crystal, your own 3D scene. Put it where it stands (its origin is the prop's foot) and set how far behind or in front of the play plane it is (`depth`). It is only for looks: nothing collides with it, and the 2D game ignores it. In 2D it draws an outline in the editor and nothing in the game; `MDS25DView` shows it in 3D.

`scene` is any 3D scene (a .glb or .gltf, or a scene of your own); without one it is the built-in `kind` (`MDS25DShapes.PROPS`). `scatter` places several copies along `scatter_width`, each a little different, for a row of grass or a stand of trees.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDS25DProp`.

**Use it in your game:** Trees, rocks and crystals behind and in front of the play plane (`depth`). `scatter` makes a row of them.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `scene` | PackedScene |  | A 3D scene to show. Empty: the built-in `kind`. |
| `kind` | String (enum) | `"tree"` | _(not documented)_ One of: `tree`, `pine`, `bush`, `rock`, `pillar`, `crystal`, `mushroom`, `crate`, `grass`, `lantern`, `stalagmite`, `arch`, `gear`, `cog`, `water_wheel`. |
| `size` | float (range) | `128.0` | How tall it is (px, like the 2D world). With a `scene`: its height is scaled to this (0: as the scene is, 1 m = 1 m). |
| `depth` | float (range) | `-1.5` | How far it stands in front of (+) or behind (-) the play plane (m). |
| `color` | Color | `Color(0, 0, 0, 0)` | Its color (transparent: the built-in prop's own). |
| `turn` | float (range) | `0.0` | Turns it around its up axis (degrees). |
| `lean` | float (range) | `0.0` | Leans it toward the camera (+) or away from it (-), about its foot (degrees), as the camera sees it whichever way it is turned. |
| `lean_side` | float (range) | `0.0` | Leans it to the right (+) or the left (-), about its foot (degrees), as the camera sees it. |
| `spin` | float (range) | `0.0` | Turns it (degrees a second; + anticlockwise as the camera sees it; 0 still): a built-in machine (`MDS25DShapes.MACHINES`) turns its wheel about the hub; a `scene` turns its part named `MDS25DShapes.SPIN_PART`, or the whole scene about its origin. |
| `glow` | bool | `false` | Makes it glow with MDS-SRP's glow (and Godot's). |
| `glow_color` | Color | `Color(1.0, 0.85, 0.5)` | _(not documented)_ |
| `glow_energy` | float (range) | `1.5` | _(not documented)_ |
| **Animation** | | | |
| `animations` | bool | `true` | Plays the animations made in its `scene` (clips baked in Blender: leaves in the wind, a flag), all at once, looping (`MDS25DSceneAnimations`); the room's controls (pause, speed) cover them too. Off: they stand still. |
| `animation_speed` | float (range) | `1.0` | How fast they play (1 as made). |
| `animation_offset` | bool | `true` | Starts each copy of a scatter at a different point of its clips, so a row doesn't sway as one. |
| **Scatter** | | | |
| `scatter` | int (range) | `1` | How many copies, spread over `scatter_width` (1: just this one). |
| `scatter_width` | float (range) | `256.0` | How wide a row the copies spread over (px), centred on the node. |
| `scatter_depth` | float (range) | `0.5` | How much deeper or nearer a copy may be (m), and how much bigger or smaller (fraction). |
| `scatter_size` | float (range) | `0.25` | _(not documented)_ |
| `scatter_lean` | float (range) | `0.0` | How much more each copy may lean, every way (degrees): fallen columns, a crooked row of posts. |
| `seed` | int | `0` | Makes a different scatter. |

### 242. `MDS25DPath`

**Is a:** `MDS25DPath` → `Node2D` · **File:** `addons/MDS25D/nodes/mds25d_path.gd`

A depth path for MDS 2.5D: put one in a room and the room's play plane bends in 3D where you say, so a corridor turns into the screen (or out of it) while the game still plays left to right in 2D. The 3D ground, characters, props and the camera follow the bend; the 2D physics doesn't change at all.

Each bend is a Vector3 in `bends`: x is where it is (px from this node, along the room), y how far it turns (degrees: positive into the screen, negative out of it) and z how wide the turn is (its radius, px; 0: 256). Bends are drawn in the editor as lines with their angle. `MDS25DView` uses the path of the room the player is in.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDS25DPath`.

**Use it in your game:** One in a room makes its corridor turn into the screen: each entry of `bends` is a place, an angle and a width.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `bends` | PackedVector3Array | `PackedVector3Array()` | _(not documented)_ |

### 243. `MDS25DClipBodies`

**Is a:** `MDS25DClipBodies` → `Node2D` · **File:** `addons/MDS25D/nodes/mds25d_clip_bodies.gd`

Moves 2D bodies by a clip of the room's own 3D scene (`scene_3d`): moving platforms, saws, rolling or swinging blades, crushers and pop-up spikes animated in Blender. Put one in the room, and under it an `MDSPlatform`, an `MDSHazard` or any other 2D node named as the part of the 3D scene it goes with (Mover1, Saw1...). Each is put where that part is, every physics frame, and the clip shown in 3D is held to the same clock: what is seen is what is stood on or hurt by, whatever speed the room's other animations play at (`scene_3d_animations`).

A part's origin is the middle of its body, and its place is keyed in the clip itself (a part under another moving part isn't followed). Parts without a 2D node are only seen; 2D nodes without a part stay where they are. Give the clip only these parts, and the scenery another clip.

Pop-up hazards (`pop_up`, by name) stay where they are placed, which is where their part is when it is out, and hurt only while it is within `pop_reach` of there. So the player standing on them while they are in never counts as on safe ground. They make their sounds as they come out and go in (`MDSHazard.set_out`), and they follow the hazard's switch (`MDSHazard.control`: TIMED, FLAG, MANUAL): while it is off, the part is held in, out of the way, in 3D too, and doesn't hurt.

Every other `MDSHazard` under it follows its switch too: while it is off its part (and the parts under it) stops where it is, in 3D as well, and goes on from there when it comes back on, so a saw stops on its rail and a crusher hangs still. A laser, fire jet or electric fence (by its `MDSHazard.look`) also goes dark: its part is hidden while it is off. A hazard always on keeps the clip's time. Hazards sound as `MDSHazard` says (each look's built-in sounds, or yours).

Each part, platform or hazard, can have settings of its own (`parts`, by name): its `speed` (one saw faster than another), `reverse` (a platform going the other way round its path), `offset` (seconds into the clip it starts at, so two alike aren't in step), `flag` (it moves only while that story flag is set: a lift a lever starts; `flag_inverted` for the other way) and `paused`. It goes as they say in 2D and 3D alike. `speeds` is the short way to give only speeds. From game code: `set_part`, `part_settings`.

It goes on while the player is in a room next door (`MDSWorldGame.stream_rooms`). Nothing moves in the editor.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDS25DClipBodies`. Put the platforms and hazards under it.

**Use it in your game:** For rooms animated in Blender: name each `MDSPlatform` or `MDSHazard` as the part it goes with, and set `clip` to the animation.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `clip` | String | `"Traps"` | The clip of the room's 3D scene that moves them. |
| `follow` | bool | `false` | They follow the clip as the room's own animations play it (`scene_3d_animations`: by a story flag, for one) instead of playing it themselves; `speed`, `speeds` and `parts` do nothing then. For footboards on a wheel that a puzzle turns. |
| `speed` | float (range) | `1.0` | How fast it plays (1 as made), platforms and hazards alike. |
| `speeds` | Dictionary | `{}` | Speeds of single parts, by name (`*` for any ending), times `speed`: `{"Saw1": 2.0, "Crusher*": 0.5}`. A name of its own wins over one with a `*`. |
| `parts` | Dictionary | `{}` | Settings of single parts, by name (`*` for any ending; a name of its own wins): `{"Mover1": {"speed": 0.5, "reverse": true, "offset": 1.5}, "Lift*": {"flag": "lift_lever"}}`. Keys: `PART_KEYS`. |
| `pop_up` | PackedStringArray | `["Spikes*"]` | Names of the `MDSHazard`s that pop up (`*` for any ending). |
| `pop_reach` | float (range) | `14.0` | How close (px) a pop-up hazard's part must be to its place to hurt. |
| `hide_2d` | bool | `true` | Hides the 2D drawing while the 3D shows. |

### 244. `MDS25DRoomStyle`

**Is a:** `MDS25DRoomStyle` → `Resource` · **File:** `addons/MDS25D/core/mds25d_room_style.gd`

How `MDS25DRoomBuilder` turns a flat room into 3D: how deep the solid ground is, the wall behind the room and the colors used where the room's own art gives none.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDS25DRoomStyle`, or **New MDS25DRoomStyle** on the property that takes it: a view's `room_style`.

**Use it in your game:** How deep the ground is, the wall behind and the colors. Set `kit` for rooms built from stone.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `depth_back` | float (range) | `3.0` | How far solid ground reaches behind the play plane (m). |
| `depth_front` | float (range) | `0.6` | How far solid ground reaches in front of the play plane (m). A little in front, so characters stand on the floor and not on its front edge. |
| `platform_depth` | float (range) | `1.2` | How deep one-way platforms are, centred on the play plane (m). |
| `platform_thickness` | float (range) | `16.0` | How thick one-way platforms are drawn (px), from their top down. |
| `kit` | MDS25DRoomKit |  | A kit of 3D pieces that dresses the rooms: stone ground, ledges, columns under platforms, an arcade of arches behind and ruins in the haze (`MDS25DRoomKit`). Empty: plain blocks. |
| **Back wall** | | | |
| `back_wall` | bool | `true` | A wall behind the room, the size of the room, so the view never looks into empty space. |
| `back_wall_depth` | float (range) | `4.0` | How far behind the play plane the back wall stands (m). |
| `back_wall_color` | Color | `Color("#1b2230")` | _(not documented)_ |
| `back_wall_margin` | float (range) | `640.0` | How far the back wall reaches past the room on every side (px), so a camera looking in at an angle near the room's edges still sees wall. |
| **Colors** | | | |
| `plain_side` | Color | `Color("#3a4456")` | Faces of tile layers and bodies, where the art has no color of its own. |
| `plain_top` | Color | `Color("#5d7a4a")` | _(not documented)_ |
| `top_lighten` | float (range) | `0.12` | How much lighter the faces on top of ground are than its sides. |
| `use_textures` | bool | `true` | Use the freeform styles' fill textures on the 3D faces (projected from the side, front and top). |
| `texture_metres` | float (range) | `4.0` | Metres a texture repeats over (with `use_textures`). |
| `roughness` | float (range) | `0.9` | _(not documented)_ |
| **Large rooms** | | | |
| `chunk_size` | float (range) | `2048.0` | The ground is merged into one mesh per square this big (px), so the parts of a large room out of view are left out of drawing (0: one mesh per kind for the whole room). |
| `draw_distance` | float (range) | `0.0` | Ground further than this from the camera is not drawn (m; 0: always drawn). |

### 245. `MDS25DRoomKit`

**Is a:** `MDS25DRoomKit` → `Resource` · **File:** `addons/MDS25D/core/mds25d_room_kit.gd`

A kit of 3D pieces that dresses every room built from its collision, so rooms look built from stone rather than plain blocks: the ground gets sandstone edges around carved cave rock, the one-way platforms become deep stone slabs held up by pillars at their edges (with room to walk inside, under and above them), ledges run along every floor's front edge, an arcade of arches stands behind the play plane and broken ruins fade into the haze far behind it. Each piece is built in (shaped from the room's 2D outlines) or your own 3D scene (`ledge_scene`, `support_scene`, `arch_scene`, `ruin_scenes`), fitted to the size it fills. Nothing here collides: the 2D room still does all the physics. Set it on `MDS25DRoomStyle.kit`; `MDS25DRoomBuilder` calls `dress` for each room.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDS25DRoomKit`, or **New MDS25DRoomKit** on the property that takes it: a room style's `kit`.

**Use it in your game:** Ledges, pillars, arches and ruins on every room built from collision. Switch off what you don't want, or give a piece a scene of your own.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| **Stone** | | | |
| `stone_texture` | Texture2D |  | The texture on the ground, the platforms and the built-in pieces, projected from the side, front and top (it repeats every `texture_metres`). Empty: built-in stone blocks. |
| `texture_metres` | float (range) | `2.5` | Metres the stone texture repeats over. |
| `stone_color` | Color | `Color("#b39878")` | The sides and fronts of the ground and platforms. |
| `top_color` | Color | `Color("#d2bf9f")` | The tops of the ground and platforms. |
| **Cave** | | | |
| `cave_inside` | bool | `true` | Thick ground and walls show rough cave rock inside, framed by a border of dressed stone; the walls at the back of the rooms under platforms are cave rock too. |
| `rock_texture` | Texture2D |  | Your rock texture. Empty: built-in rough rock. |
| `rock_metres` | float (range) | `4.5` | Metres the rock texture repeats over. |
| `rock_color` | Color | `Color("#7d6b5a")` | _(not documented)_ |
| `border_width` | float (range) | `44.0` | How wide the dressed stone border around the rock is (px). |
| `border_out` | float (range) | `0.14` | How far the border stands out in front of the rock (m). |
| **Platforms** | | | |
| `deep_platforms` | bool | `true` | Builds one-way platforms as deep, thick stone floors (`platform_depth`, `platform_height`) in place of `MDS25DRoomStyle.platform_depth` and `MDS25DRoomStyle.platform_thickness`. Their collision is unchanged. |
| `platform_depth` | float (range) | `2.6` | How deep a platform is built (m). |
| `platform_height` | float (range) | `40.0` | How thick a platform is built (px). |
| **Ledges** | | | |
| `ledges` | bool | `true` | A ledge along the front edge of every floor and platform top. |
| `ledge_scene` | PackedScene |  | Your ledge piece, repeated along each edge. Empty: a built-in stone ledge with blocks under it. |
| `ledge_height` | float (range) | `14.0` | How tall a ledge is (px). |
| `ledge_out` | float (range) | `0.2` | How far a ledge stands out in front of the ground (m). |
| `ledge_color` | Color | `Color("#8d7559")` | _(not documented)_ |
| `band_color` | Color | `Color(0, 0, 0, 0)` | A second color stripe under the ledge (the painted band of a temple). Transparent: none. |
| **Pillars** | | | |
| `supports` | bool | `true` | Pillars at the left and right edges of every one-way platform, under it down to what it stands over, and above it up to a lintel and an arch: each platform becomes a room to walk inside. |
| `support_scene` | PackedScene |  | Your pillar piece, stretched to each pillar's height. Empty: a built-in pillar. |
| `support_width` | float (range) | `34.0` | How wide a pillar is (px). |
| `support_spacing` | float (range) | `640.0` | More pillars under a platform between the two at its edges, wherever they stand further apart than this (px). |
| `support_max` | float (range) | `720.0` | The tallest pillar under a platform (px); with nothing nearer under it, it gets none. |
| `pillars_above` | bool | `true` | Pillars above each platform too, up to a lintel with an arch under it; not where something lies over the platform nearer than `above_height`. |
| `above_height` | float (range) | `224.0` | How tall the pillars above a platform stand (px). |
| `inner_walls` | bool | `true` | A wall behind the room under each platform, between its edge pillars. |
| `inner_color` | Color | `Color("#6a5848")` | _(not documented)_ |
| `walk_room` | float (range) | `0.35` | The room (m) the pillars and walls leave in front of them for the player to walk through. |
| **Arcade** | | | |
| `arcade` | bool | `true` | Rows of arches behind the play plane, filling the room from its bottom to its top. |
| `arch_scene` | PackedScene |  | Your arch piece, fitted to each arch. Empty: a built-in arch with its piers. |
| `arch_width` | float (range) | `288.0` | How wide one arch is, pier included (px). |
| `arch_height` | float (range) | `352.0` | How tall one row of arches is (px). |
| `pier_width` | float (range) | `56.0` | How wide a pier between arches is (px). |
| `arcade_depth` | float (range) | `4.5` | How far behind the play plane the arcade stands (m), past `MDS25DRoomStyle.depth_back`. |
| `arcade_thickness` | float (range) | `0.8` | How thick the arcade is (m). |
| `arcade_color` | Color | `Color("#9d8366")` | _(not documented)_ |
| **Ruins** | | | |
| `ruins` | bool | `true` | Broken columns, blocks and arches scattered far behind the arcade. |
| `ruin_scenes` | Array[PackedScene] | `[]` | Your ruin pieces, picked at random. Empty: built-in broken stone. |
| `ruin_density` | float (range) | `6.0` | Ruins per 1000 px of room width. |
| `ruin_depth` | float (range) | `9.0` | The nearest (m behind the play plane) and furthest ruins. |
| `ruin_depth_far` | float (range) | `16.0` | _(not documented)_ |
| `ruin_color` | Color | `Color("#bdb4a8")` | _(not documented)_ |
| **Haze** | | | |
| `haze_color` | Color | `Color("#aaa397")` | The color far things fade into, and the wall at the very back. |
| `haze` | float (range) | `0.4` | How much the arcade (half) and the ruins (most) fade into `haze_color`. |
| `back_depth` | float (range) | `22.0` | How far behind the play plane the back wall stands (m), in `haze_color`. |
| `seed` | int | `1` | Picks the ruins and the ledge blocks; the same seed builds the same room. |
| `separate_seeds` | bool | `false` | Each rule picks at random on its own, so changing one step (its ledges, say) leaves the others (the ruins) where they were. Off: the steps share one row of random picks, as kits always have; turning it on moves the ruins and ledge blocks of a room once. |
| **Rules** | | | |
| `rules` | Array[MDS25DRule] | `[]` | The steps that dress a room, run from first to last (`MDS25DRule`). Empty: the built-in ones (borders, ledges, supports, arcade, ruins). Give your own list to leave steps out, change their order or add rules of your own. The built-in rules read the settings above, and a step switched off there (such as `ledges`) stays off here too. |

### 246. `MDS25DArtStyle`

**Is a:** `MDS25DArtStyle` → `Resource` · **File:** `addons/MDS25D/core/mds25d_art_style.gd`

One look for everything MDS 2.5D draws in 3D, so built-in shapes, your models and the rooms built from collision all match: flat toon bands of light, and an outline. Set it on `MDS25DView.art_style`; the view restyles rooms, props, objects and characters as it makes them (`apply`). Each material keeps its colors, textures, vertex colors and glow.

**Add it in Godot:** FileSystem dock > right-click > **Create New > Resource...** > `MDS25DArtStyle`, or **New MDS25DArtStyle** on the property that takes it: a view's `art_style`.

**Use it in your game:** Toon bands and an outline over rooms, props and models alike, so bought models match.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `shading` | Shading | `Shading.TOON` | STANDARD: Godot's own lighting (only the outline changes); TOON: bands of light. |
| `bands` | int (range) | `3` | How many bands of light (toon). |
| `shade` | float (range) | `0.35` | How dark the shaded side is (0 black, 1 no shading). |
| `rim` | float (range) | `0.25` | A light edge on the silhouette (0 none). |
| **Outline** | | | |
| `outline` | bool | `true` | _(not documented)_ |
| `outline_color` | Color | `Color(0.06, 0.05, 0.08)` | _(not documented)_ |
| `outline_width` | float (range) | `0.025` | How thick the outline is (m). |
| `outline_rooms` | bool | `false` | Rooms built from collision get no outline (their flat faces don't outline well). |

### 247. `MDS25DCamera`

**Is a:** `MDS25DCamera` → `Camera3D` · **File:** `addons/MDS25D/nodes/mds25d_camera.gd`

A Camera3D that sees exactly what the 2D camera of its viewport sees. Right before every frame is drawn it reads the viewport's canvas transform (where `MDSRoomCamera` or any Camera2D put the view: centre, zoom, room transitions, shake) and places itself so the play plane (z = 0) lines up with the 2D picture pixel for pixel. Things behind the plane (z < 0) then move slower than the play plane as the view scrolls, with real perspective, and things in front move faster. It reads the transform of the viewport it is in, so a copy inside another viewport that shares the 2D world (MDS-SRP's world layer) follows that viewport and never drifts from it. `MDS25DView` makes these; a hand-made one works too.

**Add it in Godot:** `MDS25DView` makes it; you rarely add one yourself.

**Use it in your game:** Move the 2D camera (`MDSRoomCamera`) and it follows. Set the angle on the view.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `pixels_per_metre` |  | `MDS25DSpace.DEFAULT_PPM` | Pixels in one metre (the same as the `MDS25DView`). |
| `view_angle` | float (range) | `30.0` | How wide the perspective is, top to bottom (degrees). Small: flat, like a long lens; large: deep. The camera stands as far back as it needs to keep the play plane at its 2D size. |
| `follow` | bool | `true` | Follow the 2D view by itself, right before each frame is drawn. Off: call `sync`. |
| `follow_in_editor` | bool | `false` | Also follow in the editor (for previews). |
| `tilt` | float (range) | `0.0` | With an orthographic projection: how far it looks down at the play plane (degrees). The world it sees must be stretched up to match (`mapping`: `MDS25DView` does it). |

### 248. `MDS25DFigure`

**Is a:** `MDS25DFigure` → `Node3D` · **File:** `addons/MDS25D/nodes/mds25d_figure.gd`

The built-in 3D figure of `MDS25DModel`: a jointed body (hips, torso, head, two arms, two legs) posed from an MDS state each frame, so a character can be seen in 2.5D before it has a model. It faces +z in its own space and stands on y = 0, `height` metres tall.

**Add it in Godot:** `MDS25DModel` makes it while it has no `model`; you don't add it.

**Use it in your game:** Set its colors on the `MDS25DModel`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `height` | float | `1.0` | _(not documented)_ |
| `color` | Color | `Color("#d9a441")` | _(not documented)_ |
| `limb_color` | Color | `Color("#8a5a2b")` | _(not documented)_ |

### 249. `MDS25DCreature`

**Is a:** `MDS25DCreature` → `Node3D` · **File:** `addons/MDS25D/nodes/mds25d_creature.gd`

The built-in 3D enemies of `MDS25DModel`: one for each built-in enemy look (`MDSEnemy.Look`: crawler, bat, turret, beetle, worm, knight) and one for bosses, in the enemy's own color and size, moving with its state (walking legs, flapping wings, a turning barrel, a crawling worm, a knight's swing). So every enemy of a game is 3D before it has a model. It faces +z in its own space and stands on y = 0.

Creatures of the same kind, size and color share their meshes and materials: the first is made, the others copy it (`warm` makes one ahead). A new creature then needs no new shaders, so a room full of enemies shows at once, as the player goes through a door.

**Add it in Godot:** `MDS25DModel` makes it for an enemy with no `model`; you don't add it.

**Use it in your game:** It takes the enemy's color and size by itself.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `kind` | String (enum) | `"crawler"` | _(not documented)_ One of: `crawler`, `bat`, `turret`, `beetle`, `worm`, `knight`, `boss`. |
| `size` | Vector2 | `Vector2(0.6, 0.55)` | Its size (m): x across (its length, nose to tail), y tall. |
| `color` | Color | `Color(0.72, 0.36, 0.3)` | _(not documented)_ |

## 13. The player's insides: state machine, input buffer and states

You only open these to add an ability or change how one behaves.

### 250. `MDSStateMachine`

**Is a:** `MDSStateMachine` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/state/mds_state_machine.gd`

A finite state machine shared by the player, enemies and bosses: its `MDSState` children are the states, by name. Only the current one runs (its physics_update, update and handle_input). `transition_to` changes state when the target's `MDSState.can_enter` allows it; `force` changes it anyway (hurt, death, locks). A state added after the machine is ready (as a player adds new states to an older scene) joins it too.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSStateMachine` to set its properties.

**Use it in your game:** The player's and enemies' state machine: one child per state, named after it (`Idle`, `Dash`...).

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `initial_state` | StringName | `&""` | The state to start in. Empty: the first child state. |
| `body` | Node |  | What the states drive. Empty: the machine's parent. |
| `self_driven` | bool | `true` | Drive the states from this node's own process callbacks. Off: the body calls `physics_step` (the player does, to order input, states and movement). |

**Signals** (Node dock > Signals, to connect): `state_changed(from: StringName, to: StringName)`

### 251. `MDSState`

**Is a:** `MDSState` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/state/mds_state.gd`

A state of an `MDSStateMachine`: a child of it, named after the state ("Idle", "Dash"). Override the virtuals; `body` is what the machine drives (the player, an enemy) and `machine` the machine itself. Only the current state's `physics_update`, `update` and `handle_input` run.

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSState`.

**Inspector properties**:

_No Inspector properties of its own._

### 252. `MDSPlayerState`

**Is a:** `MDSPlayerState` → `MDSState` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player_state.gd`

A state of `MDSPlayer`'s state machine. An ability state sets `required_ability`: it can only be entered while the player has that ability (`MDSPlayer.has_ability`: granted by `MDSWorldGame.grant_ability`, or lent by equipment). A game adds an ability with an `MDSAbilityData` .tres and a state script extending this one, added under the player's StateMachine; `MDSPlayer.try_air_moves` and `MDSPlayer.try_ground_moves` try every state whose `trigger` says where it starts.

The helpers (`run`, `fall`, `land_or_fall`) are the shared movement: run and air control, gravity, and the moves the player can go into from the ground or the air.

**Add it in Godot:** A child of the player's `StateMachine` node, named after the state.

**Use it in your game:** Base of a player state. To add an ability, extend it, set `required_ability` (the ability id) and `trigger` (GROUND, AIR, ANY), and add the node under the player's `StateMachine`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `required_ability` | String | `""` | The ability it needs (empty: none). |
| `trigger` | Trigger | `Trigger.NONE` | _(not documented)_ |
| `priority` | int | `0` | The higher, the earlier the shared transitions try it. |
| `animation` | StringName | `&""` | Animation played on entering it (empty: the state's name in snake_case). |

### 253. `MDSInputBuffer`

**Is a:** `MDSInputBuffer` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_input_buffer.gd`

Remembers presses for a moment, so a jump pressed just before landing still jumps, and a dash or an attack pressed during another move still happens after it. `MDSPlayer` calls `record` every physics frame, before its states run; states ask `has` and `consume`.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSInputBuffer` to set its properties.

**Use it in your game:** Remembers presses for a moment (jump buffering). Your code or tests can call `press("jump")`.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `actions` | PackedStringArray | `["jump", "dash", "attack", "special", "grapple", "fly", "shadow", "time", "throw"]` | The actions it remembers (`BUILT_IN`). A player adds any built-in action an older scene's buffer lacks. |
| `default_window` | float | `0.12` | How long (s) a press is remembered when the asker gives no time of its own. |

### 254. `MDSPlayerVisual`

**Is a:** `MDSPlayerVisual` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player_visual.gd`

The player's placeholder look: a small cloaked figure drawn in code (no art needed), facing the way it moves, squashed when crouching or sliding, stretched when dashing, leaning on walls. Swap it for an AnimatedSprite2D named "Visual" (animations named after the states: idle, run, jump, fall, dash...) and `MDSPlayer` plays those instead.

**Add it in Godot:** Part of the player or an enemy: they make it when it's missing. Add your own with **Add Child Node** > search `MDSPlayerVisual` to set its properties.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `size` |  | `Vector2(28, 60)` | _(not documented)_ |
| `cloak_color` |  | `Color(0.18, 0.2, 0.28)` | _(not documented)_ |
| `body_color` |  | `Color(0.92, 0.9, 0.86)` | _(not documented)_ |
| `trim_color` |  | `Color(0.85, 0.3, 0.3)` | _(not documented)_ |

### 255. `MDSPlayerPowers`

**Is a:** `MDSPlayerPowers` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player_powers.gd`

The player's powers over time and place, a child of `MDSPlayer` named "Powers".

- `shadow` (R, gamepad left trigger), with the `shadow` ability: the first press leaves the player's shadow (`MDSPlayerShadow`) where it stands; the next press takes the player back to it at once, and the shadow is gone. A shadow fades after `shadow_time` seconds (0: it stays), and is gone when the room changes or the player dies.
- `time` (T, gamepad left stick press), with the `slow_time` ability: everything but the player runs at `slow_scale` for `slow_duration` seconds, then `slow_cooldown` seconds pass before it can again. Pressing it again ends it early. Enemies, shots, platforms and hazards slow down; the player moves, jumps and attacks at full speed. A hit-stop during it comes back to the slowed speed, not to full speed (`MDSGameplay.set_base_time_scale`).

Both count time as the player feels it, not slowed time.

**Add it in Godot:** Part of the player: it makes it when it's missing. Add your own with **Add Child Node** > search `MDSPlayerPowers` to set its properties.

**Inspector properties**:

| Property | Type | Default | What it does |
|---|---|---|---|
| `shadow_time` | float | `0.0` | Seconds a shadow lasts (0: until it is used, the room changes or the player dies). |
| `shadow_color` | Color | `Color(0.55, 0.4, 1.0, 0.6)` | The shadow's tint. |
| `slow_scale` | float | `0.35` | How fast everything but the player runs while time is slowed. |
| `slow_duration` | float | `4.0` | Seconds time stays slowed. |
| `slow_cooldown` | float | `3.0` | Seconds after slowed time ends before it can start again. |
| `blocked_states` | PackedStringArray | `["Locked", "Rest", "Dead"]` | States the powers can't be used in. |
| `shift_cooldown` | float | `0.25` | Seconds between two steps from plane to plane. |
| `shift_nudge` | float | `14.0` | How far to the side a step to another plane may move the player to fit there (px). |

**Signals** (Node dock > Signals, to connect): `shadow_placed(at: Vector2)`, `shadow_returned(from: Vector2, to: Vector2)`, `slow_time_started()`, `slow_time_ended()`, `rewound(object: Node2D)`

### 256. `MDSPlayerShadow`

**Is a:** `MDSPlayerShadow` → `Node2D` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player_shadow.gd`

The shadow the `shadow` power leaves: a faded copy of how the player looked, where it stood. It does nothing itself; the player is taken back to it on the next press. It keeps the player's state, facing and body size, so a 3D view can draw it as a see-through figure.

**Add it in Godot:** `MDSPlayerPowers` makes it; you don't add it yourself.

**Inspector properties**:

_No Inspector properties of its own._

### 257. `MDSGameplayDebug`

**Is a:** `MDSGameplayDebug` → `Node` · **File:** `addons/MetroidvaniaDeveloperSystem/gameplay/editor/mds_gameplay_debug.gd`

Runtime debug hotkeys (debug builds only, when project setting debug_keys is true): F1: overlay (state names, hitboxes, velocity) F2: grant all abilities in the world file F3: invulnerability toggle F4: noclip toggle F6: print get_save_data() F7: 25% speed toggle

**Add it in Godot:** In a room scene: Scene dock > **Add Child Node** (Ctrl+A) > search `MDSGameplayDebug`.

**Inspector properties**:

_No Inspector properties of its own._

### The player's states

Children of the player's `StateMachine`. Core states always work; ability states only once the ability is granted (`required_ability`). Each plays the animation of its name in snake_case (`wall_slide`) on an `AnimatedSprite2D` visual. Their shared Inspector properties come from `MDSPlayerState`: `required_ability`, `trigger` (where the shared transitions try it: NONE, GROUND, AIR, ANY), `priority` and `animation`.

| State | Needs | What it does |
|---|---|---|
| `MDSPlayerIdleState` | always | Standing on the ground. |
| `MDSPlayerRunState` | always | Running on the ground. |
| `MDSPlayerJumpState` | always | Rising: a jump from the ground (or just after walking off it: coyote time), or in the air with the `double_jump` ability (an air jump). Releasing jump early cuts it short (`MDSMovementConfig.jump_cut_multiplier`). Entered with `{keep_velocity: true}` (a pogo bounce) it keeps the velocity it is given. |
| `MDSPlayerFallState` | always | In the air, going down (or anywhere in the air no other state is). |
| `MDSPlayerCrouchState` | always | Down held on the ground: the body is half as tall (low passages), and the player stops. Down + jump on a one-way platform drops through it. Getting up needs room overhead. |
| `MDSPlayerAttackState` | always | A rooted attack (the charged attack): the player stands its ground until the attack is over. |
| `MDSPlayerHurtState` | always | Hit: pushed back (`MDSKnockback`) and without control until the hit-stun ends. |
| `MDSPlayerDeadState` | always | Health ran out: down, no control, while `MDSGameplay` takes the player back to its bench. |
| `MDSPlayerRestState` | always | Sitting on a bench (`MDSBench`): still until the bench gets the player up. |
| `MDSPlayerLockedState` | always | While `MDSWorldGame` changes rooms: no input, no gravity, the velocity left as it is (the game gives it back on arrival). It ends with the room change. |
| `MDSPlayerWallSlideState` | `wall_jump` | With `wall_jump`: falling against a wall while pressing toward it slides down it slowly (`MDSMovementConfig.wall_slide_speed`); jump kicks off it (WallJump). |
| `MDSPlayerWallJumpState` | always | Kicked off a wall: up and away from it (`MDSMovementConfig.wall_jump_velocity`), steering locked for `MDSMovementConfig.wall_jump_lock` seconds. |
| `MDSPlayerWallClingState` | `cling_grip` | With `cling_grip`: jumping into a wall grips it (`MDSMovementConfig.cling_on_touch`; off, it needs pressing toward the wall). A jump press while pressing toward the wall jumps up it (`MDSMovementConfig.cling_hop_velocity`) in an arc out from the wall and back (`MDSMovementConfig.cling_hop_arc`), and it grips again where the jump tops out; jumping past its top hops up onto it. With nothing pressed it slides down slowly (`MDSMovementConfig.cling_slide_speed`), and down slides fast (`MDSMovementConfig.cling_fast_slide_speed`). A jump press without pressing toward the wall kicks off (a wall jump with `wall_jump`, else `MDSMovementConfig.cling_jump_velocity`); pressing away lets go. With `MDSMovementConfig.cling_time` above 0 the grip tires and slides down. Animations: `animation` (gripping), `climb_animation` (`wall_climb`, while jumping up) and `slide_animation` (`wall_cling_slide`), each falling back to `wall_cling`. It comes before WallSlide, and gives back air dashes and air jumps. |
| `MDSPlayerWallRunState` | `wall_run` | With `wall_run`: jumping beside a wall while pressing toward it runs up it (`MDSMovementConfig.wall_run_speed`), slowing to nothing over `wall_run_time`; past the wall's top it hops up onto it. Jumping into an `MDSRunWall` while pressing left or right runs along it (`wall_run_side_speed`, `wall_run_side_time`). Jump kicks off (a wall jump with `wall_jump`, else `wall_run_kick`). One run each way until the player lands or grips; it gives back the air dashes. Animations `wall_run` and `wall_run_side`. |
| `MDSPlayerDashState` | `dash` | With `dash`: a burst along the ground (`MDSMovementConfig.dash_speed` for `MDSMovementConfig.dash_time` s), then `MDSMovementConfig.dash_cooldown` s before the next. |
| `MDSPlayerAirDashState` | `air_dash` | With `air_dash`: a dash in the air, straight across (gravity waits), up to `MDSMovementConfig.air_dashes` times before landing. |
| `MDSPlayerSlideState` | `slide` | With `slide`: down + dash on the ground slides along it, the body half as tall, under low gaps (`MDSMovementConfig.slide_speed` for `MDSMovementConfig.slide_time` s). Under a low ceiling it ends crouching, until there is room to stand. |
| `MDSPlayerLedgeGrabState` | `ledge_grab` | With `ledge_grab`: falling past the top of a wall it faces, the player catches its edge and hangs there. Up or jump climbs on (LedgeClimb), down or away lets go. |
| `MDSPlayerLedgeClimbState` | always | Climbing up onto a ledge held by LedgeGrab: the player rises over its edge onto the top, then stands. |
| `MDSPlayerClimbState` | `climb` | With `climb`: on a ladder or vine (`MDSClimbable`), up or down climbs it, free of gravity (`MDSMovementConfig.climb_speed`); jump leaps off it. |
| `MDSPlayerSwimState` | `swim` | With `swim`: in water (`MDSSwimZone`) the player swims freely (`MDSMovementConfig.swim_speed`) instead of sinking; jump at the surface leaps out. |
| `MDSPlayerGlideState` | `glide` | With `glide`: falling with jump held, the player glides down slowly (`MDSMovementConfig.glide_fall_speed`) and steers; letting go of jump ends it. With `toggled` (the options' "Glide: press to toggle") a jump press while falling starts it and the next one ends it, so jump needn't be held. |
| `MDSPlayerFlyState` | `fly` | With `fly`: pressing fly (G, gamepad B) takes off, on the ground or in the air, and the player flies in any direction with no gravity (`MDSMovementConfig.fly_speed`, `MDSMovementConfig.fly_accel`). It lasts `MDSMovementConfig.fly_time` seconds; pressing fly again ends it early and keeps what is left, and landing fills it again. Animations: `animation` (`fly`) and `ending_animation` (`fly_end`, falling back to `fly`) for the last `ending_time` seconds. |
| `MDSPlayerGrappleState` | `grapple` | With `grapple`: pressing grapple hooks the nearest `MDSGrapplePoint` in reach (`MDSMovementConfig.grapple_range`) and in sight, and pulls the player to it (`MDSMovementConfig.grapple_pull_speed`); the speed carries on after. |
| `MDSPlayerSwingState` | `swing` | With `swing`: hands coming within `MDSMovementConfig.swing_catch` px of an `MDSSwingPoint` in the air catch it, and the player swings below it like a pendulum. Left and right pump it (`swing_pump`), it slows a little (`swing_damping`), never past `swing_max_angle` (a rope never past `swing_rope_max_angle`). Jump lets go with the swing's speed and a push up (`swing_jump_boost`); down drops off. Animation `swing`. |
| `MDSPlayerGroundPoundState` | `ground_pound` | With `ground_pound`: down + dash in the air slams straight down (`MDSMovementConfig.ground_pound_speed`); it breaks `cracked_floor` breakables (`MDSBreakable`) it lands on and hits what is under it. |

## Appendix A: editor-only objects (not for your game)

These build the MetDevSys dock and the Room view inside the Godot editor. You never add them to a game.

- `MDSWorldPanel`: Non-linear mode: draw rooms freely on a world map, place scenes on it, connect them with Hollow Knight-style gates and group them into areas
- `MDSMetSysPanel`: MetSys mode: map viewer, room annotator and progression analyzer for MetSys' grid-based MapData.txt.  Layout: a tool panel on the left (like MetSys' editor), the map canvas in the middle and a sidebar with Rooms / Inspect / Progress / Issues / Stats tabs.
- `MDSWorldCanvas`: Free-form world map editor for non-linear mode.  Rooms are drawn and placed anywhere in world pixels (any size, any shape made of rectangles), grouped into colored areas and connected by named gates, like a Hollow Knight map
- `MDSMapCanvas`: Interactive schematic map of one MetSys layer.  Rooms are drawn by their exact cell footprint (irregular rooms included) with outlines only on the room perimeter, passages as gaps, and ability gates as colored locks
- `MDSRoomView`: Room view (the "actual view" next to the map view): paint a room scene's terrain, background and decorations with brushes or shapes (rectangles, irregular blobs, curved sides), or generate a starting cave from the room's shape on the map
- `MDSRoomCanvas`: The Room view's painting surface: shows a room scene at its real size and paints its tile layers (see `MDSRoomPainter`).  Left drag paints with the current brush, middle/right drag pans, the wheel zooms
- `MDSSidePanel`: The left tool panel of MetDevSys, like MetSys' editor: every button and picker stacked in foldable sections, so the map canvas gets the rest of the screen
- `MDSTilePalette`: Tile palette of the Room view: the room tileset's spritesheets, with tiles to pick for the Terrain, Background and Decor brushes
- `MDSGeometryChecker`: Runs `MDSRoomCheck` on room scenes in the background, one room per frame, for the Issues tab's Geometry category
- `MDSMovementInspectorPlugin`: Inspector plugin for `MDSMovementConfig`: previews the jump arc (height and distance computed from tunables) next to the default 1152x648 room size for scale.
- `MDSFightPanel`: The Fight editor, a mode of the MetDevSys panel: a fight's moves as a graph.
- `MDSCharacterAnimationDialog`: "Set up animations...": imports spritesheets for a player, an enemy or a boss and gives each of its states, moves and attacks an animation.
- `MDSDungeonGenerateDialog`: The settings of a procedural dungeon (`MDSDungeonGenerator`) made from the panel (the Dungeon... buttons of Map tools and the Areas tab): style (Flowing or...
- `MDSWorldGenerateDialog`: The settings of several connected areas generated at once (`MDSWorldGenerator`), made from the panel (the World... buttons beside Dungeon...): how many areas...
- `MDSAreaTilesDialog`: An area's Tiles for the Generate world and Generate dungeon dialogs: the tileset its rooms paint with, the looks a room is picked from (terrains of that...
- `MDSParallaxTester`: The Parallax tester: a parallax background (`MDSParallaxBackground`, from a scene or a room) seen through a simulated camera that pans, circles or is dragged...
- `MDSRenderingTools`: The editor's Rendering menu for MDS-SRP (Project > Tools > MDS Rendering, and the MetDevSys panel's Scenes > Rendering): layer names, putting the selection on...
- `MDSSrpDebugger`: The editor's line to the running game's `MDSPipeline`: hears its pass timings (with profiling on) and sends it a debug view or a profiling switch.
- `MDS25DPreview`: The 2.5D preview dock: the room open in the 2D editor, shown in 3D as the game will show it (its own 3D scene when the world names one...
- `MDSCutsceneInspectorPlugin`: Inspector plugin for `MDSCutscenePlayer` and `MDSCutsceneTrigger`: a "Preview cutscene" button at the top that plays the room from here (as "Play from here"...
- `MDSSoundInspectorPlugin`: Inspector plugin for `MDSSoundEvent`: a "Play" button at the top that plays the event as the game would (a stream picked at random, at its volume, with a pitch...
- `MDSMenuThemeDialog`: The menu themes, opened with **Scenes > Menu themes (menus, health bar, dialogue)...**: the ten templates and your own drawn live, picking the one the game shows, and designing your own from a copy.
- `MDSMcpEditor`: The MCP server's life in the editor, a child of the plugin.

## Appendix B: code helpers (no Inspector, called from scripts)

Plain classes (`RefCounted`) you call from your own scripts or tools. A few useful ones: `MDSGameplaySetup` (input actions, layers, kit settings), `MDSRoomPainter` (edit a room scene from code), `MDSFreeformConverter` and `MDSFreeformDecorator` (Convert and Decorate freeform), `MDSWorldSceneTools` (create game and room scenes), `MDSAnalysis` (the Progress tab), `MDSDamageInfo` (one hit).

- `MDSAnalysis`: Metroidvania-oriented analysis of the room graph.  - Progression "spheres": starting from the start room, everything reachable with the abilities you have is sphere 0; abilities found there unlock sphere 1, and so on (the same logic item randomizers use)
- `MDSAnalysisViews`: The Progress, Issues and Stats sidebar tabs, shared by the MetSys and non-linear panels.  The host panel implements:
- `MDSAnnotations`: Designer annotations that MetSys' MapData.txt has no place for: room names and types, boss labels, build status, ability gates on doors, extra links (elevators, cross-layer transitions), map pins and notes.  Stored as JSON next to the map file ("MapData.txt" -> "MapData.mds.json") so it can be versioned and diffed
- `MDSAreaGenerator`: Generates an area of the world map
- `MDSAreaTools`: Areas of the world map handled as one piece: their cells and outline on the paint grid, moving one (it slides up to its neighbours, never over them), and the doors (connected gate pairs) made where rooms touch: between the rooms of an area, and between two areas that come to touch (`AUTO_LINK` doors, taken out again when they part).  A "group" is an area's name, or `#room_id` for a room that is in no area.
- `MDSCollectibles`: The collectibles index: every item, upgrade, ability and secret wall a player can find, room by room, so the map can mark what is still to find and the game can count completion without loading every room. The World panel's scan writes it into the world file; `totals` and `percent` count it
- `MDSDamageInfo`: One hit: how much, of what type, the push it gives, how long the game freezes when it lands, what dealt it, and which breakable kinds it breaks
- `MDSDrawingTracer`: Trace drawing: turns a picture of a room (a sketch, a paint-over, a level drawing made in any paint program) into the room's terrain, background and foreground
- `MDSEdgeBand`: Meshes for shader-skinned freeform shapes (`MDSFreeformStyle.fill_material`, `MDSFreeformStyle.edge_material`)
- `MDSEnvironment`: The environment effects (`MDSEnvironmentEffect`) and weather presets, and the weather of areas and rooms.  Weather is written as a comma-separated list of: - effects, by id (`EFFECTS`): `rain`, `fog`, with settings in parentheses if you like: `rain(angle=-20, density=0.8)`, `dust_storm(blows_toward=left)`, `fog(color=#3a4350)`; - presets (`PRESETS`): `storm`, `sandstorm`, `blizzard`...; - scenes of effect nodes: `res://weather/my_storm.tscn` (effects in it with `MDSEnvironmentEffect.fit_room` are sized to the room)
- `MDSExporters`: Text exports of the map: JSON (tools/pipelines), Graphviz DOT (room graph) and a Markdown design document (reviews, sharing with the team).
- `MDSFreeformConverter`: Convert to freeform: turns a room blocked out with tiles, collision polygons or straight-edged freeform shapes into organic freeform terrain, keeping its layout: every doorway, step and floor stays where it was.  - `Rock.` The solid tiles, static bodies and blockout shapes join into as few shapes as they make, running on past the room's edges (out of the camera's sight)
- `MDSFreeformDecorator`: Decorate freeform: scenery placed relative to a room's freeform rock, kept out of doorways and away from everything in the room. - `Hanging`: stamps (ivy, hanging moss...) hung under ceilings and ledges. - `Floor plants`: stamps (ferns, flowers, grass...) along floors. - `Structures`: background shapes from `MDSShapeGenerators` (broken columns, ruined arches, garden walls, mounds) standing on flat floors, with leaf stamps on top; and stalactite curtains under flat ceilings. - `Foreground framing`: leaf silhouettes in the room's free corners
- `MDSFullViewTools`: The Full view's own tools (see `MDSRoomView.open_full`), on `canvas` in its Full view mode
- `MDSGameText`: The game's text in the player's language: `t`, `tf` (a pattern translated before its values go in), `tn` and `tnf` (plurals), the kit's catalogs in `locale/game/` (`ensure_loaded`), the languages the game can show (`languages`), `set_language`, right to left (`shows_right_to_left`) and where letters end for the typewriter (`letter_ends`). In the editor every function gives the text as written.
- `MDSGameTextTools`: Gathers every text the player reads, the kit's and the game's (items, abilities, enemies, conversations, NPCs, lore tablets, prompts, area titles and objectives), into one translation template (`export_pot`, `res://locale/game_text.pot`); the World panel's Export > Game text to translate.
- `MDSGameplaySetup`: Project setup of the Gameplay Kit, run by the plugin when the editor starts: input actions, collision layer names and the kit's project settings (`metroidvania_developer_system/gameplay/...`)
- `MDSGameplayUi`: What the kit's screens share: the theme (`THEME_PATH`, a `Theme` a developer can swap for their own), text sizes scaled by the options, small widget builders, finding the game and the kit from a UI node, and `add_to`, which puts every kit screen under a game's UI layer (Create game scene uses it).
- `MDSGeometry`: Polygon helpers shared by the freeform tools (repair, Convert to freeform, Decorate, Fill outside shape) and the room checks
- `MDSGraph`: Mode-independent room graph consumed by `MDSAnalysis`.  Built from a MetSys map (`from_metsys`) or a non-linear world (`from_world`), so progression, save distance, routes and design checks work the same in both modes.
- `MDSHealthBar`: A bar of health in one piece, for the player, mana or a boss: a hit's piece stays a moment and drains, healing flows in, low health beats, a higher maximum makes it longer. `MDSHud` uses it; it can stand anywhere else (`show_value`).
- `MDSLegacy`: The names the plugin used before 3.1, from its first name, Interactive Dev Panel (IDP), so projects made with them keep working
- `MDSMapImageImporter`: Import map image: turns a picture of a map (a PNG exported from MDS or MetSys, a map made in another tool or drawn in a paint program, a screenshot of a game's map) into rooms on the world map, its areas and the doors between them
- `MDSMapModel`: Parsed, analysis-friendly view of a MetSys MapData.txt file.  Mirrors MetSys' own loader (MapData.gd): cells are grouped into rooms by flood-filling across "no border" (-1) edges, so irregular multi-cell rooms (L, T, U shapes...) keep their exact footprint
- `MDSMapStyle`: How rooms are drawn on the non-linear map, in the editor and in-game (MDSWorldMapView).  Rooms are drawn cell by cell on the world's paint grid, each cell picking the tile that matches which of its sides are room edges, tinted with the room's area color: - Built-in tilesets ("handdrawn", "blueprint", "chunky") are generated in code. - "tileset:res://path.png": your own tileset
- `MDSMenuBoard`: The panel of a menu theme behind a `PanelContainer`'s contents, as the dialogue box, the shop and notices have it (`dress`).
- `MDSMenuTheme`: How the game's screens look, the pause menu's map and inventory first of all, then (`whole_game`) the health and mana bars, dialogue, shops, notices, prompts and the title screen: colors, fonts, frames, surfaces, how rooms are drawn and items laid out. A resource; `templates` lists the ten that come with MDS and MDS 2.5D, `of_world` gives the one picked for a world.
- `MDSNotchFill`: Fill outside shape: an irregular room's scene covers its bounding box, but the cells of the box outside the room's shape on the map (its notches) belong to the neighbouring rooms
- `MDSOptions`: The player's options, kept in `path` (`user://mds_options.cfg`) and applied when the game starts (`MDSGameplay` loads them) and whenever `MDSOptionsMenu` changes one: bus volumes, key and button bindings, window mode, and accessibility: game speed, assist mode (damage taken ×1, ×0.5 or ×0), screen shake and flash intensity (0 turns them off), camera motion (MDS's Glide or Cut, never glide), text size, how fast dialogue text comes (Slow to Instant), input glyphs, toggled glide and the language (`language`, Auto by default: the system's).
- `MDSPathStamps`: Lays the sprites of an `MDSStampSet` along a drawn path: the Stamps tool's Along a path mode and `mds_room_stamp_path`. Pieces go end to end or every `spacing` px, turned with the path (`align`, at most `max_tilt`), picked by steepness (`flat`, `slope` and `wall` categories, or `by_slope` matching the set's category names), upright and stacked on walls, standing on the stroke or hanging from it (`stand`); with `random` off, one sprite (`pick`). `place` returns where the pieces go, `describe` what was made of them
- `MDSPlayHere`: Editor side of "Play from here": picks the game scene that should host the room, writes a play request and runs the launcher scene, which boots that game scene in the room.  No game code is needed for MetSys-style games: any scene whose root script extends MetSysGame, or simply has a `starting_map` property or a `load_room(path)` method, is found automatically
- `MDSSoundTools`: The editor's side of sound effects: makes the project's `MDSSoundBank` and sets it in Project Settings (`ensure_bank`), lists and sets its events (`describe`, `set_event`) and gives the Issues tab its note on events with no sound yet
- `MDSRoomCheck`: Physics-level checks of a room's real geometry: whether the player actually gets through
- `MDSRoomDressing`: Room dressing helpers for quickly dressed or generated rooms, where props float, sink into floors or stand inside each other:  - `fit_to_floor`: objects that stand (save points, shops, NPCs, see `MDSRoomObjects.stands`) are put on the floor under them, or lifted out of the ground they are buried in, then stepped along their floor out of any platform. - `declutter`: taking objects in order of importance, each one that overlaps another steps sideways along its own floor to the nearest clear spot, at least a gap away from everything; a decoration with nowhere to go is removed. - `overlaps`: the objects that stand in or behind each other (the Issues tab's "objects overlap").  Importance (`Rank`): fixtures (doors, machines, ladders, lifts, protected areas) and enemies never move, then objects that stand move first, then everything else, bigger first
- `MDSRoomObjects`: The things in a room scene that are not its terrain or scenery: save points, shops, characters, enemies, props, mechanisms
- `MDSRoomPainter`: Paints the actual contents of a room scene: its "Background", "Terrain", "Decor" and "Foreground" TileMapLayers (with Godot's terrain autotiling), its freeform shapes (`MDSFreeform`), its stamps (sprites from an `MDSStampSet`; `add_stamps_along` lays them along a path, `refresh_stamps` points placed ones at their changed set again) and the environment effects in its "Effects" node (`MDSEnvironmentEffect`: rain, steam vents, lava...)
- `MDSRoomSketches`: Room outlines drawn at their actual size in the Full view (a rectangle, an ellipse, a polygon or a curvy freehand shape) before they are rooms on the map, and `generate`, which makes them rooms
- `MDSRuntime`: Runtime side of the panel's "Play from here" action.  The editor writes a request file and runs the launcher scene (`nodes/mds_play_launcher.tscn`), which boots your game scene in the chosen room: it sets `starting_map` (and `custom_run`, if present) before the game's `_ready`, then places the player
- `MDSSceneScanner`: Scans room scenes for gameplay features (collectibles, bosses, save points...), ability metadata and terrain, so the map can show what is actually inside every room.  Node metadata understood by the scanner (set in the Inspector, "Add Metadata"): - `mds_grants` (String or Array): abilities/items picked up here, e.g
- `MDSShapeGenerators`: Scenery outlines made from a few parameters, for freeform shapes: ruins and rock that stand on a floor (column, broken arch, garden wall, mound) or hang from a ceiling (stalactite curtain)
- `MDSStampCollision`: Stamps that collide (`MDSSolidStamp`): traces the opaque part of a stamp's region into a solid or one-way body (cached per texture and region), cleaned for physics so it always collides. `set_mode(sprite, mode)` with `"none"`, `"solid"` or `"platform"`; `mode_of(sprite)`
- `MDSTerrainShapes`: Shape brushes for the Room view: the cells of a dragged rectangle filled as a plain block, an irregular rock blob, or a mass with one curved side (floor hills, bowls, ramps, quarter-pipes, overhanging ceilings, curved walls...).  A curved side is the free face of the shape; the opposite side is its flat base: "Top curved" is ground whose surface follows the curve, "Bottom curved" hangs from a ceiling, "Left curved" sticks out of a wall on the right, "Right curved" out of a wall on the left
- `MDSTilesetFactory`: Generates a starter pixel-art tileset ("mossy cave") so rooms can be painted before any art exists
- `MDSUi`: Small widget helpers shared by the MetSys and non-linear panels.
- `MDSValidator`: Checks the map for data errors and common metroidvania design problems
- `MDSWorldSceneTools`: Keeps rooms on the world map and their scenes in sync (non-linear mode).  - `place_scene`: a scene dropped on the map becomes a room of the paint cells its terrain covers (`footprint`), with its gate nodes as map gates (`join_placed` connects them to the rooms it touches). - `create_scene_for_room`: a room drawn on the map becomes a new scene with bounds guides and one `MDSGate` per map gate. - `import_gates` / `write_gates`: sync gates in either direction. - `ensure_gate_nodes`: add the MDSGate nodes a scene lacks (the panel calls it whenever gates are added or connected on the map). - `fit_room_to_scene`: resize the room to the scene's actual content.
- `MDSWorldValidator`: Checks for non-linear worlds: rooms, scenes, gates and layout, plus the shared progression/design checks from `MDSValidator`.
- `MDSDungeonGenerator`: The procedural dungeon generator: makes a whole area of the world map for a style (`MDSStyleProfile.flowing`, `MDSStyleProfile.interlocked` or your own).
- `MDSWorldGenerator`: Generates several connected areas at once, each a dungeon of its own style (`MDSDungeonGenerator`).
- `MDSProgressionGenerator`: Writes the plan of an area (`MDSProgressionGraph`) for a style (`MDSStyleProfile`): a main route split by locks (abilities, keys, levers), saves before hard...
- `MDSGeneratedScenes`: Turns generated rooms into rooms that can be played: each room gets a scene, a cave painted through it (`MDSWorldSceneTools.generate_area_caves`) and the...
- `MDSTraversal`: What a player can cross with which abilities, in tiles.
- `MDSRoomLooks`: Which tiles each generated room is painted with, from its area's Tiles (see `MDSStyleProfile.looks`): a look picked for each room from the area's looks, by...
- `MDSHybridRooms`: Rooms built from blocks and shafts, for Generate cave's "hybrid" style (see `MDSCaveShapes.STYLES`), after the hybrid approach of Dead Cells' level design: the...
- `MDSScreenRooms`: Rooms built a screen at a time, like the rooms of a hand-made platformer, for Generate cave's "screens" style (see `MDSCaveShapes.STYLES`): the room is walled...
- `MDSCaveSkeleton`: Caves as a trunk and branches, carved out of solid rock: shafts (the trunks) crossing a few levels of horizontal passages (the branches), chambers and halls...
- `MDSMoveLibrary`: Ready-made moves, each a tuned attack to add to a fight as it is or to change: cuts, slams, dives, volleys, beams, summons, burrows and finishers, then the...
- `MDSCombatStyles`: Twenty ways to fight, built from `MDSMoveLibrary`'s moves.
- `MDSMoveRecipes`: Whole fights built from moves, each a starting point to change or copy.
- `MDSAttackFX`: An attack's effect, played once: a blade's arc as the player swings, a flash and sparks where a blow lands, fire, ice or lightning for a hit of that type, a...
- `MDSHitParticles`: Particles flying off whoever is hurt, player or enemy: blood or ink thrown the way the blow went, sparks off armour, embers from a burn, ice chips, feathers...
- `MDSInDepth`: Moves a 2D object out of the play plane, toward the camera or away from it, and back (what an `MDSPendulum` in DEPTH does): make one for the object and call `put()` every physics frame. Platforms, hazards and what can be held go by it, and MDS 2.5D draws it there.
- `MDSHazardSounds`: Built-in sounds for `MDSHazard`s, made in code (no sound files): for each look a sound as it turns on, a sound while it is on (looped), a warning before it...
- `MDSAsepriteImport`: Reads what Aseprite exports (File > Export Sprite Sheet, or its command line): a picture and a .json with each frame's place and length and the tags.
- `MDSParallaxImport`: Builds an `MDSParallaxBackground` from a folder of numbered pictures (`1.png`, `2.png` ... `44.png`): one picture layer per image, the lowest number farthest...
- `MDSLooks`: Ready-made Looks (`MDSPipelineAsset`s), built in code and saved as .tres in rendering/presets/ (tools/srp/make_presets.gd writes them).
- `MDSLights`: The `MDSLight`s of a scene: what the `MDSPipeline` sends to its `MDSLightPass` each frame, and how lit a point is for gameplay (`light_at`), worked out on the...
- `MDSRenderLayers`: The 2D render (visibility) layers MDS-SRP uses, and helpers that put nodes on them.
- `MDSScreenEffects`: Gameplay screen effects drawn by the running `MDSPipeline` over the whole picture: a hit flash, a hurt vignette, the color split of a big impact, desaturation...
- `MDSGpuTier`: Picks an MDS-SRP quality for the graphics card the game runs on (the pipeline's "Auto" quality), and steps it down when frames run slow (`MDSGpuTier.Governor`).
- `MDSWind`: Wind for foliage, from the running Look (`MDSPipelineAsset.wind_direction`, `MDSPipelineAsset.wind_strength`, `MDSPipelineAsset.gust`; Look volumes blend them).
- `MDS25DSpace`: How MDS's 2D world (pixels, y down) maps onto the 3D world of MDS 2.5D (metres, y up).
- `MDS25DRoomBuilder`: Turns a flat MDS room into 3D, made only from what already collides in it: solid freeform shapes (Terrain and Platform roles), the collision of tile layers...
- `MDS25DMeshCollision`: 2D collision made from a room's own 3D scene (the room value `scene_3d`, a model made in Blender or any 3D scene): the scene is cut at the play plane, and what...
- `MDS25DModelCheck`: Checks a 3D model before it is used with MDS 2.5D (`MDS25DModel`, `MDS25DView.enemy_models`, `MDS25DObject`, `MDS25DProp`) and says what to fix: whether it is...
- `MDS25DSceneAnimations`: Plays the animations made in a 3D scene: a room's own 3D scene (`scene_3d`), a prop's scene, any model with clips baked in Blender or another 3D tool (a...
- `MDS25DBackground`: An animated 3D background behind a room in MDS 2.5D (made by `MDS25DView`, one per room shown): - a sky far behind (its `sky_depth`): the room's own animated...
