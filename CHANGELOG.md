# Changelog

All notable changes to the Metroidvania Developer System. Versions follow [Semantic Versioning](https://semver.org/): a new major version can need changes in your project (see the README's upgrading notes), a minor one only adds.

## [Unreleased]

### Added

- **Room preview and plan graph in the World dialog**: the **World...** dialog now lays the world out as you change its settings, like the Dungeon dialog: a **Rooms** tab with every area's rooms in its colour and a **Plan graph** tab, for the whole world or one area (**Show**). Clicking a room, on either tab, selects it and names its area, its place in the plan, what it hands out and what its doors need; a room of another area switches the view to that area. The layout is made on a worker thread and is the one **Generate** makes. `MDSWorldGenerator.preview()` gives it without touching the world; the drawing both dialogs share is `MDSPlanViews`.

- **Screens style for generated dungeons** (`MDSStyleProfile.screens()`, **Screens** in the Dungeon and World dialogs): rooms are rectangles of whole screens, 1 to 3 across and 1 to 3 down (`MDSAreaGenerator.partition_screens`), with doors on the screen grid (`MDSAreaTools.add_screen_door`) so neighbouring rooms line up at their openings. Their scenes are painted in the new `screens` cave style (`MDSScreenRooms`): walled all round and filled edge to edge, with stepped ground, a hill now and then, rock from the ceiling and walls, floating blocks, and in tall rooms shelves at each screen's floor with planks across the gap.

- **Generated caves the player moves through**: rooms built by **Create room scenes** are checked with the game's own player (`MDSRoomCheck.player_from_movement`, from `MDSMovementConfig`; a world's `player` setting still wins) and with a new route check (`MDSRoomCheck.check_routes`): from each door the player walks, jumps, drops off edges and drops through one-way floors, and must reach every other door and get back out from every floor it can drop onto. New issue kinds `route`, `unreachable` and `pit`. To pass it, the painter gives steps too high to climb a tile at their foot, builds ledges up out of drops the player can't climb out of (`MDSRoomPainter.smooth_floors`, `climb_out`), opens low pinches between floors and rock (`open_pinches`), and puts one-way planks across narrow climbing shafts and doorways for a player whose jump is lower than its body is tall. A room that still fails is painted again with wider passages and with ledges where the check found the player stuck, and the best try is kept (`build()` reports each room's `margins`).

- **Platforms that help the player through, not in the way**: thin floating rock in a generated cave (a slab or a ledge off a wall, not outdoors or in an arena, at most two rows thick, two to eight tiles across, over a floor the player already reaches) becomes a one-way plank, jumped up through and dropped through, instead of rock the player hits their head on (`MDSRoomPainter.thin_rock_to_planks`). Planks no one reaches from the doors are taken out (`drop_unreached_planks`), and the planks up shafts and through floor and ceiling doorways are half as wide, on alternate sides, so a climb is a zigzag of platforms rather than a ladder (a ladder again where a room is painted a second time because the player got stuck).

- **A boss fight checked in a real window**: two GPU cases (`boss_fight_start`, `boss_fight_later`) play the boss moves demo's Showman fight on a real RenderingDevice, check that the fight started and the boss is on screen, and compare the frames with golden pictures. They run on their own with `--fixed-fps 60` (a second CI step), so the fight takes the same steps on each run; `run_gpu`'s `--print-pictures` prints failed pictures into the log.

- **Playtest heatmap**: the game counts the deaths and the time played in each room into its exploration file (`MDSWorldGame.room_deaths`, `room_seconds`, `note_death`, written every room change, every death and every 10 seconds), and the World map's new **Playtest (time and deaths)** colour mode shows them: rooms from blue to red by their time, deaths as a number in each room's corner, a legend and a summary in the status bar.

- **Enemies find a way round walls** (`MDSRoomNavigation`): rooms with enemies or spawners get a navigation built from their collision when they load (`MDSWorldGame.room_navigation`), and flyers (swoop and return) and walkers (chase) steer along it with `MDSEnemy.steer_toward` instead of heading straight for the player; a chasing walker also steps off a ledge when the player is below. Each enemy can turn it off (`use_navigation`). `MDSRoomCheck.solid_polygons` gives a room's solids as outlines.

- **Several areas at once** (`MDSWorldGenerator`, the **World...** button beside **Dungeon...**): generates 2 to 6 connected areas as one undo step, each a dungeon of its own style and name. The abilities are shared out between the areas in order, each area opens off an earlier one through a door into its start that needs the last ability the area before it hands out, and the whole world is played from the first area's start and kept only when every room is reached. Each area remembers the world it was made with (`gen.world`). **Create room scenes** works for the whole world. `MDSDungeonGenerator` gained `entrance_near` (cells its start room has to touch) and `own_undo_step`; `MDSWorld.discard_since_checkpoint()` takes back a step that failed half way; `MDSAnalysis.find_quests` can leave the project's quests out.

- **Room scenes for generated dungeons** (`MDSGeneratedScenes`): the Dungeon dialog's new **Create room scenes** option gives each generated room a scene, a cave in the cave style of its place in the plan, and its objects: an `MDSBench` in save rooms, an `MDSAbilityPickup` for each ability it hands out, a key `MDSPickup`, an `MDSSwitch` for a lever, an `MDSBossArena` with an `MDSBoss` in the boss room, and an `MDSGateBarrier` on each door with requirements. Objects stand on floors the player reaches, away from the doors. Every room is then checked as the Issues tab does, and rooms with problems are named. Building again replaces only the objects it placed.

- **Status effects** (`MDSStatusEffect`, `MDSCureEffect`): poison and burn hurt every tick, slow cuts speed, freeze holds still. `MDSHealth` holds them (`apply_status`, `has_status`, `remove_status`, `clear_statuses`, `get_speed_factor`, `is_frozen`; signals `status_applied`, `status_ended`, `statuses_changed`), scaled by the target's resistance to the status's damage type (0 is immune) and stacked by its `stacking` rule. `MDSAttackData.status` and `status_chance`, and `MDSHazard.status` and `damage_type`, apply them on a hit. Ticks give no invulnerability and no hurt reaction. The player runs slower and loses control while frozen; an enemy's moves slow or stop. The target is tinted with particles, `MDSSfx` plays `status_<id>` (four new default sound events), and `MDSHud` shows the player's statuses with their time left (`show_statuses`). Statuses end at a bench, on death and with `MDSCureEffect`. Built-ins `poison`, `burn`, `freeze` and `slow` in `gameplay/data/status/`. Status names are part of the game's translation catalog.

- **Quests** (`MDSQuestData`, `MDSQuestStep`): a quest is a title, a description, steps done one after another and rewards (items, money, flags). `MDSGameplay` starts them (`start_quest`, `quests_database`, a quest's own `start_when`, or a dialogue line's new `start_quest`), completes each step when its `done_when` condition is met or code calls `complete_quest_step`, gives the rewards, and saves where each stands (save version 2, migrated). Signals `quest_started`, `quest_step_completed` and `quest_completed`. A quest marker sits on the map at the current step's room, `MDSObjectiveBanner` shows quest steps (`show_quests`), and the pause menu's Journal lists quests above the lore entries. New condition `quest:<id>` for doors, objectives and dialogue. The Progress tab lists quest steps with their sphere, and the Issues tab names a step that can never complete or a door waiting for a quest that doesn't exist. Quest text is part of the game's translation catalog.

- **Cutscenes** (`MDSCutscene`, `MDSCutsceneStep`, `MDSCutscenePlayer`, `MDSCutsceneTrigger`): a cutscene is a list of steps: lock or unlock the player, camera focus, frame and release, move an actor (the player walks along the floor), dialogue, wait, set a flag, branch on a condition to a labelled step, animation, sound, music and fade. Steps run in turn, or beside the next ones with `wait` off. A trigger plays it once (kept in the save) on touch or interact; a player node plays it as the room starts or from code. A skippable cutscene ends on Start or Esc with the rest of its steps done at once. The inspector's **Preview cutscene** plays the room from there and runs it. `MDSPlayer` can be held still by reason (`lock_input`, `unlock_input`) and walked to a point while locked (`walk_to`). The play request carries an optional cutscene (`MDSRuntime.write_play_request`, `MDSPlayHere.play`). On the Gameplay Objects menu and `mds_room_place` (`cutscene_trigger`); MCP tool `mds_cutscene_create`.

- **The game in the player's language** (`MDSGameText`): every text the Gameplay Kit shows the player goes through Godot's translation in the main domain, with the game's own translations: menus, notices, prompts, the HUD, the shop, the map, the dialogue box, and the names and descriptions from the game's data (`get_display_name()` translates; ids don't change). Text put together with values is translated as a pattern first (`MDSGameText.tf`, `tn`, `tnf`). The kit ships its text translated into Russian, Hindi and Tamil (beta) in `locale/game/`, with the template `mds_game.pot` (`tools/l10n/extract.gd -- --game` makes it; `sync.gd -- --game` checks the catalogs). The Options get a **Language** row (Auto follows the system's; saved in `user://mds_options.cfg`) once there is a translation. The dialogue box reads right to left for Arabic, Urdu, Persian and Hebrew when that translation exists, and types letter by letter as the reader sees letters (a Hindi or Tamil letter with its marks at once; `MDSGameText.letter_ends`).

- **Game text export** (`MDSGameTextTools`): World panel **Export > Game text to translate (.pot)**, and `mds_export` with format `pot`, write one template of every text the player reads, the kit's and the game's (items, equipment, abilities, enemies, conversations and choices, NPCs, lore tablets, prompts, area titles, subtitles and objectives), each once with the files it comes from.

- **Secret covers** (`MDSSecretCover`): the foreground over a hidden place fades as the player walks in and stays open in the save. It takes the room's foreground inside it when the game runs, has no collision, counts as a secret toward completion and plays the new sound event `secret_found`. The Room view's Select tool has **Make secret cover**, which places one over the selected tiles and shapes; it is also on the Gameplay Objects menu and `mds_room_place` (`secret_cover`). The scanner marks rooms with one as having a hidden passage.

- **Shortcut door** (`MDSShortcutDoor`): a barrier and a switch on one side of it in one node. It names its own flag, opens only from the switch's side and stays open in the save; the analysis treats it as one-way until opened. On the Room view's Gameplay Objects menu and `mds_room_place` (`shortcut_door`).

- **Platforms and movers**: `MDSPlatform` (one-way or solid), `MDSMovingPlatform` (a route of points or a `Path2D`, ping-pong or loop, starting always, on touch or on a condition), `MDSCrumblingPlatform`, `MDSTimedPlatform` (a cycle with a phase and a warning blink, or a condition), `MDSFallingPlatform`, `MDSElevator` (named stops in one room, ridden with interact, a call switch at each stop), `MDSSpring` (launches to a set height from the movement config) and `MDSConveyor`. All are on the Room view's Gameplay Objects menu and `mds_room_place`; the Effect tool drags a moving platform's route and an elevator's stops. The room check counts them: a platform is a floor along its route, a spring an extra jump of its height, so a gap only a lift crosses is no longer reported. The scanner lists them under each room's `platforms`.

- **Items and completion** (`MDSCollectibles`): the World panel's scan writes an index of every item, upgrade, ability, map and secret wall into the world file, room by room. `MDSWorldGame.completion()` counts what was found, by area too, with a percent weighted by the new world setting `completion`; the pause menu shows it over the map, saves keep a summary and the title screen shows each slot's percent. `MDSWorldMapView` marks a room's items once visited or mapped (`show_item_marks`, `item_marks_when`, `show_taken_items`) and each area's percent (`show_area_completion`); Create game scene turns item marks on. Area maps: `MDSMapPickup`, `MDSMapStation` and `MDSMapEffect` call the new `MDSWorldGame.map_area()`, kept in the exploration file and the save (signal `area_mapped`, `completion_changed`). The Issues tab lists pickups that come back every visit, the Stats tab and `mds_analysis` give the counts. Saves made before have no summary, and the title screen shows no percent for them until they are saved again.

- **Sound effects** (`MDSSfx`, `MDSSoundBank`, `MDSSoundEvent`): an `MDSSfx` in the game (Create game scene adds one) hears the kit by itself and asks for an event by name as things happen: the player's jumps, double jumps, landings, steps, dashes, hurts and death, attacks and hits, parries, enemies hurt and killed, pickups and currency, abilities, breakables, switches, gates and arena doors, benches, dialogue letters, and the menus (`ui_move`, `ui_confirm`, `ui_back`). Every event starts silent, so a game plays as before until an event has a stream. An event picks one of its streams at random (never the same twice in a row) and a pitch from its range, plays where it happens (or everywhere, for menus) on its bus, and keeps to its `cooldown` and `max_voices`. `MDSSfx.play(&"event", node_or_position)` plays any event from code and does nothing without an MDSSfx.
  - **Sounds of their own:** `MDSAttackData.swing_sound` and `hit_sound`, `MDSEnemyData.hurt_sound` and `death_sound`; `MDSAnimationClip.frame_sounds` plays events on an animation's frames (step sounds on a run; without them steps follow `MDSSfx.footstep_stride`).
  - **Audio buses:** the plugin adds the Music, SFX and UI buses a project lacks (sending to Master at 0 dB) and saves the bus layout; `MDSGameplaySetup.ensure_audio_buses()`. `MDSMusic.bus` is now `Music` (Master when the project has no Music bus).
  - **Editor:** Scenes > **Sound bank** makes the project's bank (`res://sound_bank.tres`, every default event), sets it in Project Settings (`metroidvania_developer_system/gameplay/audio/sound_bank`) and opens it; the Inspector has a **Play** button on every sound event; the Issues tab notes the events with no sound yet (`MDSSoundTools`).
  - **MCP:** `mds_catalog` lists the events (kind `sound_events`), `mds_gameplay_setup` makes the bank (`sound_bank`), `mds_sound_event_set` sets an event. The tool list drops `idempotentHint`, which MCP reads only on tools that write, to stay inside its size budget.

- **Procedural dungeon generator** (`MDSDungeonGenerator`): makes an area that plays like a metroidvania, in a Flowing style (a few big rooms, one route, an escape run) or an Interlocked style (many small rooms, loops, keys and levers) (`MDSStyleProfile.flowing()`, `.interlocked()`, or your own; `ori()` and `silksong()` remain as deprecated aliases). A plan comes first (`MDSProgressionGenerator`, `MDSProgressionGraph`): a main route split by locks (abilities, keys, levers), saves, parallel routes, loops (some needing an ability found later), side branches with reward spots, one-way shortcuts, a boss and, for Flowing, an escape run; what opens each lock is placed by an assumed fill so the area can always be finished, then the plan is played to check it. The plan is laid onto rooms cut from an area outline (loops that don't close get a short corridor; shortcuts open where rooms touch) and written into the world as one undo step, with room types, grants, door requirements, one-way gates and a `gen` value per room and area. `MDSTraversal` turns the Gameplay Kit's movement numbers into what each ability set can cross between a room's gates (`traverse` signatures) and checks that doors needing an ability really need it (`check_world()`: too easy, blocked).

- **Dungeon... button** in the panel (Map tools and the Areas tab) opens `MDSDungeonGenerateDialog`: style, area name and color (a free color to start; `MDSDungeonGenerator.area_color`), room count, seed, abilities found and already held, with a live check of the plan, a Plan graph tab drawing the plan's places and links (locks and one-way links marked), and a Rooms tab previewing the rooms it lays out (laid out on a worker thread, the same rooms Generate makes; start, saves, boss and rewards colored, locked and one-way doors marked) before it writes the area as one undo step. `MDSDungeonGenerator.preview()` and `best_layout()` lay an area out without writing it.

- **MDS-SRP, the painted look** (see the rendering README's "The painted look"): six new Looks, **luminous_grove**, **glowshroom_hollow**, **misty_marsh**, **drowned_sanctum**, **ashen_heights** and **stormy_ridge**, and `examples/srp/srp_painted_demo.tscn`.
  - **Look volumes and overrides**: `MDSLookOverride` (only the settings it lists), blended in by `MDSLookVolume` (a box with `blend_distance`, `priority`, `global_volume`), `MDSLookBlendByFlag` (follows a progress flag), a room's or area's `look_override`, or `MDSPipeline.set_override()`/`clear_override()`.
  - **Depth bands and depth of field**: new render layers 5 Far and 6 Near; `MDSDepthCompositePass` blurs and fogs the far band and blurs the near band into a silhouette. `MDSDepthLayer.band` (AUTO from `depth`).
  - **2D lighting**: the Look's `ambient_color`/`ambient_level`, `MDSLight` (flicker, pulse, shadows from the new Occluder layer 8), `MDSLightShape` (Light layer 7), `MDSLightPass`; `MDSLightSensitive` makes light gameplay (signals, show/hide, solid only when lit), `MDSLights.light_at()`.
  - **Rim and back light** on the new Actor layer 9 (`MDSRimLightPass`); the pipeline tags `actor_groups` by itself.
  - **Atmosphere**: `MDSAtmospherePass` (lit height fog with drifting noise, sky gradient, dust), `MDSDustMotes` on the new Dust layer 10; `MDSGodRaySource` up to four at once, colored, with a radius or directional, blocked by the near band.
  - **Water**: `MDSWaterSurface` and `MDSWaterPass` (reflection, refraction, depth color, surface glow, caustics, spring ripples with `splash()`); `MDSWater.pipeline_water`, `MDSSwimZone` splashes.
  - **Glow and exposure**: `MDSBloomPass.mode` WIDE (a mip chain, `knee`, `clamp_max`, `scatter`, `anamorphic`, `lens_dirt`), `MDSLensFlarePass`, `MDSExposurePass` (eye adaptation; `MDSPipeline.room_changed()`).
  - **Motion effects and wind**: `MDSScreenEffects.radial_blur()`, `zoom_pulse()`, `streak()`, `bullet_time()`, `corruption()`, `exposure_pulse()`, `motion_scale`; hooks `streak_on_dash`, `burst_on_ability`, `dip_on_darker_room`. A Look's wind (`wind_direction`, `wind_strength`, `gust`) reaches shaders as the `mds_wind` global (`MDSWind`); a sway shader, and MDS grass and moss `follow_look_wind`.
  - **Pipeline**: passes have a stage (`COMPOSITE`, `HDR`, `GRADE`, `DISPLAY`) and share textures (`publishes()`/`consumes()`, checked in the inspector); per-pass GPU timings (`profiling`), `debug_view`, an F9 stats overlay and a **Debugger > MDS-SRP** tab; `fixed_time` for repeatable pictures; GPU picture tests in `tests/gpu`.
  - **Rendering menu**: far, near and world bands, actor, sways in wind; add light, light shape, Look volume, water surface, dust motes.
  - **MCP**: `mds_srp_set_look_param`, `mds_srp_add_volume`, `mds_srp_assign_bands`, `mds_srp_debug_view`, `mds_srp_stats`; `look_override` on areas and rooms; `render_looks` lists override keys.

- **MDS-SRP crossfades:** a new Look fades in over `MDSPipeline.transition_time` (0.8 s) instead of cutting, also to and from no Look; `switch_look(look, time)`, `MDSPipelineZone.transition_time`, `transition_finished`. Layers the two Looks share are kept.

- **MDS-SRP gameplay screen effects:** `MDSScreenEffects.of(node)`: `flash()`, `hurt()`, `impact()`, `set_desaturate()`, `set_low_health()` (a heartbeat), with `flash_scale` for a reduce-flashing option. `MDSScreenEffectsHooks` plays them from the Gameplay Kit (hurt, low health, death, boss start); **Scenes > Rendering > Add screen-effect hooks**.

- **MDS-SRP color lookup tables, grain and color split:** `MDSGradePass.lut` (a strip of N tiles of N x N, graded in any image editor from `luts/lut_neutral_32.png`), `lut_strength`, `grain`, `aberration`. Ready-made LUTs in `rendering/luts/`.

- **MDS-SRP retro and style passes**, after the grade: `MDSOutlinePass` (a line around the new **Outline** render layer, bit 4; **Selection: outlined** in the Rendering menu, an Outline filter in the Room view), `MDSPixelatePass`, `MDSPosterizePass` (levels or a palette, ordered dithering; palettes in `rendering/palettes/`) and `MDSCRTPass`. New Looks: **storybook**, **old_film**, **retro_crt**, **handheld_green**. The SRP demo plays the effects (H, F, I, G, L) and steps through every Look (Left/Right).

- **Your own Looks in the Look fields' menu:** the **+** menu of a Look field (World settings, Areas tab, room inspector) lists the project's `MDSPipelineAsset` files under **Your Looks**, from any folder, rebuilt each time it opens so a Look made meanwhile is there (`MDSLooks.find_in_project()`, `MDSLooks.is_look_file()`). It listed only the ready-made Looks, so a new Look file had to be dragged in or typed.

- **MDS-SRP, a 2D render pipeline** (`rendering/`): a Unity-style scriptable render pipeline for 2D. `MDSPipeline` runs a **Look** (`MDSPipelineAsset`): render layers (SubViewports sharing the game's World2D, each drawing one set of visibility layers) and ordered passes (GLSL compute shaders on the render thread), shown full-screen under the HUD through a `Texture2DRD`. Passes: **bloom** from the emissive layer (or a brightness threshold), **distortion** from direction maps (with color split), **god rays** from an `MDSGodRaySource` (from the emissive layer or the picture's bright parts), and a **grade** (soft-highlight or ACES tonemapping, exposure, contrast, saturation, tint, vignette). Write your own by extending `MDSRenderPass`. Forward+ and Mobile; with Compatibility or headless it turns itself off.
  - **Looks per world, area and room**: the panel's World settings (**Look**, **Render quality**), the Areas tab and the Inspect tab have a Look field; `MDSWorldGame` swaps the Look as the player arrives (`render_pipeline`, `room_look`, `get_look_value()`, `apply_look()`). Seven ready-made Looks (`MDSLooks`): `default`, `spirit_forest`, `ember_depths`, `moonlit_caves`, `sunken_ruins`, `haunted_crypt`, `crisp_pixels`.
  - **Render layers** (`MDSRenderLayers`): 1 World (every node's default, so games draw through unchanged), 2 Emissive, 3 Distortion, 20 UI. The pipeline puts CanvasLayer content on UI and gives glowing items' parents the emissive layer. The plugin names the layers in Project Settings.
  - **Nodes**: `MDSDistortionMask` (heat haze, water ripple, shockwave with `pulse()`), `MDSDepthLayer` (a Parallax2D with depth fog in the Look's fog color), `MDSPipelineZone` (another Look while the player is inside), `MDSGodRaySource`.
  - **Rendering menu** (Scenes > Rendering in the panel, and Project > Tools > MDS Rendering): name the layers, mark the selection as world, glowing, glow only or distortion (parents included), add a pipeline, a god-ray source, a distortion mask or a Look zone; undoable. The Room view's Layers section filters by render layer.
  - Light-giving environment effects (light shafts, wisps, fireflies, embers, forge sparks, lava, lava falls, lightning) draw on the emissive layer too (`MDSEnvironmentEffect.glows()`); `MDSBackdropView` hands its distance to a running pipeline.
  - MCP: `look` on worlds, areas and rooms, `render_quality` on worlds, `mds_catalog` kind `render_looks`.
  - `examples/srp/srp_demo.tscn` shows it; `tools/srp/make_presets.gd` writes the Looks' .tres.

### Changed

- The room check (the Issues tab's Geometry check and `MDSRoomCheck`) treats an `MDSGateBarrier` as open: a locked door no longer counts as a blocked passage or an exit out of reach.

## [3.6.0] - 2026-12-09

### Changed

- **`mds_room_place` keeps a stamp's `name`** (it was ignored for stamps), refuses an `index` the set doesn't have, and puts stamps in `StampsForeground` too.
- **Dragged rooms line up with their neighbours.** In the Full view, rooms moved with the Rooms tool and scenes dragged in follow the mouse a world-grid step (a tile) at a time, their top-left corner on the grid, so their tiles line up with the rooms around them; against a room off the grid they stop on the last grid step that fits. Snap to cells off moves them to the pixel, as before. Arrow nudges stay exact.
- **Rooms on the map keep their outline while dragged.** The map styles drew a room as the paint cells whose middles fall inside it, counted on the world's paint cells: a room off them (moved by the grid) or not a whole number of them (drawn on the grid, sized to its scene) was drawn shifted and a cell bigger or smaller, the shape jumping and changing size during a drag. A room's cells are now counted from its own corner, stretched a little to its exact size, and drawn there, in the editor's map and the in-game map (`MDSWorld.get_room_frame_cells()`).
- **The World map's scene previews follow their rooms** after an undo, a redo, a nudge or a move made in the Full view (they stayed where the room was until the layer changed).
- **A faster Full view.** Dragging 12 rooms of a 140-room world: 43 ms a frame to 6 ms. Panning zoomed out: 11 ms to 6 ms; at 30% zoom: 11 ms to 5 ms. Moves and resizes no longer make the world ask the file system again for every room's scene (`MDSWorld._touch_layout`); a drag moves only the rooms it moves and shows the whole view again when it ends; outlines and gates are drawn in one batch per color and room names are shaped once (`MDSFullViewTools.draw_text`); rooms show their pictures rather than their scenes up to 35% zoom, where the pictures are as sharp (`MDSRoomCanvas.full_live_zoom()`); the editor panel looks for gate changes once a frame. `MDSWorld.revision` counts the world's changes.

### Added

- **Stamps along a path** (`MDSPathStamps`): the Stamps tool's **Along a path** box makes a drag draw a stroke, and on release the category's sprites are laid along it end to end (`overlap` 0.3 of a piece, or every `spacing` px), each turned with the stroke (**Turn**; never more than `max_tilt`, 70 degrees). The rock and ledge pieces of a terrain sheet so make ground that follows a curve, the thing a freeform shape's strips can't do with whole pieces. **By slope** picks each piece by how steep the stroke is there from the set's categories by name: ledge (or ground, floor, platform...) on the flat and, turned, on slopes steeper than `slope_angle` (20 degrees; a ramp drawn sloped would lean twice as much, so ramps go on slopes only when named), cliff (or wall, column, pillar) on walls steeper than `wall_angle` (60 degrees); `flat`, `slope` and `wall` name the categories outright. On walls the pieces stand upright, mirrored to face out of the wall, and stack by their height (`upright_walls`). **Hang** (`stand: under`) hangs terrain pieces from the stroke, their top on it, so the stroke is the ground's surface; otherwise they stand on it, sunk `sink` px. The side that faces the sky is up (`side: auto`), so a stroke drawn right to left makes the same ground; under a ceiling pieces stay upright. Random pieces, sizes and flips follow the Stamps tool's **Random** and **Size** (Random off lays only the sprite picked in the list, as clicks do; `random: false` with `pick`); the same `seed` lays the same pieces. One undo step for the lot, which is selected. In code: `MDSPathStamps.place()`, `MDSRoomPainter.add_stamps_along()`, `MDSRoomCanvas.place_stamps_along()`. MCP: `mds_room_stamp_path` (with `dry_run` to see what it would lay).
- **Stamps that collide** (`MDSStampCollision`, `MDSSolidStamp`): a stamp can be **Solid** ground or a one-way **Platform**, its shape traced from the opaque pixels of its sprite (cached per region). The outline is cleaned for physics: thin wisps such as leaves, roots and grass are left out, it is simplified, crossings are untied and crumbs dropped; a part Godot still can't split into convex shapes collides by its edges, so a solid stamp always collides. The Stamps tool's **Collision** list sets it for the stamps placed next, by click or along a path. Such a stamp is an `MDSSolidStamp` (a Sprite2D) with the `mds_stamp_collision` metadata; it builds its body when it enters the tree, so it collides in the game, and keeps it through undo and saving. MCP: `collision` on `mds_room_place` (stamps) and `mds_room_stamp_path`.
- **Refresh placed stamps** from their set: a stamp copies its set's texture, region and anchor when placed, so a set whose sheet was redrawn or whose regions moved left the room's stamps as they were. Stamps now remember their set's file (`mds_stamp_set` metadata), and the Stamps tool's **Refresh placed** (`MDSRoomPainter.refresh_stamps()`, `MDSStampSet.refresh_sprite()`) gives them their sprite again from the set as it is on disk, keeping their position, size and angle. Stamps placed before this are matched by their texture. MCP: `mds_room_stamps_refresh`.
- **Freeform wall edges:** a freeform style's **Wall edges** (`wall_texture`, `wall_color`, `wall_width`, `wall_inset`) draw a strip along the steep edges between the tops and the bottoms, the cliff faces that had no strip, its top row outside as on top edges (a top strip works there too); `wall_clumps` grows a stamp category out of them, turned to face out (`MDSFreeform.wall_runs()`).
- **Animated objects in rooms** (`MDSAnimatedProp`): trees swaying, bushes, banners, lamps, made from spritesheets, picture frames or an Aseprite file in the same **Set up animations...** dialog as the player's and the enemies'. It plays in one of three modes (`mode`): **Always** loops its `idle` animation whatever passes; **When passed through** rests on its first frame and plays `pass` while the player, an enemy or a boss passes through it; **Always, and when passed through** (the default) loops `idle` and plays `pass` while something passes through, then loops again. A looping `pass` plays over and over while the body is in it and ends its round when the last one leaves. `pass_groups` says who sets it off (`player`, `enemy`, `boss` by default), and only while they move (faster than `min_speed`, 20 px/s) or act (attack, or do a move) in it: one standing still in it doesn't. Signals `body_passed_in` and `body_passed_out`. Each starts on a frame of its place, so a row of them doesn't move in step. It draws itself, in the editor too, and stands on its position (`anchor`, the bottom middle by default). Its animations are a file, `*.animated.tres`, which many objects share: editing it changes them all.
  - **Two new Room view layers**, **Animated (background)** (behind the terrain) and **Animated (foreground)** (in front of everything), in the scene's `AnimatedBack` and `AnimatedForeground` nodes. They show and hide, solo, undo and save like the stamps' layers.
  - **The Animated tool** lists the project's `*.animated.tres` with their first frame. A click places the one picked, standing there, with the **Size**, **Flip**, **Plays** (the mode) and **Passed by** (Player, Enemies, Bosses) set; the last two also change the selected objects; drag its handles to resize it, Shift+click removes one, and the **Layer** list moves the selected ones. **New...** makes a file and opens its animations; **Edit...** opens the picked one's.
  - In code: `MDSRoomPainter.add_animated()`, `animated_at()` and `ANIMATED_GROUPS`, `MDSAnimatedProp.find_in_project()` and `create_file()`.
- **Character animations frame by frame.** In **Set up animations...**, an animation can be made of frames picked one by one (`MDSAnimationClip.custom_frames`, each an `MDSAnimationFrame`): cells of several spritesheets and single pictures in one animation, each frame with its own length and offset. The **Frames** strip under the sheet lists them; ◀ ▶, **Duplicate**, **Delete** and **Reverse** change them, **Length** (and **All**) and **Offset** set the selected one, **Add to the end** makes a drag over the sheet add frames, and **+ Pictures...** adds pictures as frames. An animation plays **Forward**, **Reverse** or **Ping-pong** (`MDSAnimationClip.direction`). The preview pauses and steps a frame at a time. Every change is one undo step.
- **Aseprite import.** **Aseprite...** imports a sprite sheet exported from Aseprite (its `.json`, Hash or Array, with the picture beside it), or an `.aseprite` file, which Aseprite itself exports when it is installed (Editor Settings `metroidvania_developer_system/aseprite/path`, the `ASEPRITE` environment variable, or where it is usually installed). Each tag becomes the animation its name says (`Attack` is `attack`); frame lengths become the fps and each frame's length, a tag's direction and repeat are kept, and trimmed frames stay in place. Frames on a grid become a spritesheet. **Reimport** reads the exports again after the art changed (`MDSCharacterAnimations.aseprite_files`). In code: `MDSAsepriteImport`, `MDSCharacterAnimationDocument.import_aseprite()`.
- **Pictures of single frames:** **Picture frames...** makes animations of pictures like `run_01.png, run_02.png`: those named alike make one animation in number order, for the state or move their name says (`MDSCharacterAnimationDocument.import_sequence()`).

- **Fifty fighting-game moves** in the move library, in five new kinds ([docs/combat_styles.md](docs/combat_styles.md)): ranged specials (acid spit, fireballs, frost ball, fire breath, harpoon pull...), rushes and kicks (zig-zag slam, torpedo launch, slide kick, drill kick...), wind and storm (wind swirl, twin tornadoes, cyclone spin, thunder clap...), earth, ice and fire (spike line, quicksand, lava geyser, meteor fall...) and combo strings (jab, jab, uppercut; brutal flurry...). Their hits carry a damage type, so they land with its effects and particles. `MDSMoveZones` places zones on the floor under the player (`FLOOR_AT_PLAYER`), and `MDSMoveShoot` lobs shots that come down on the player (`LOB_AT_PLAYER`).
- **Move looks** (`MDSMoveLook`, in `MDSMove.look`; [docs/combat_styles.md](docs/combat_styles.md#move-looks)): what a move's zones, beams, shockwaves and trails are made of (ten areas: laser, fire, ice, lava, acid, lightning, void, water, earth spikes, wind), what its shots are (eight: orbs, fireballs, acid bubbles, ice shards, rocks, spark orbs, void orbs, blades), how its areas warn, and which effects it plays. Each is a shader (`gameplay/shaders/moves/`), so any look goes on any move. Eleven presets. A move without a look wears the look of the move holding it. Library moves come in the look of their element, and `MDSMoveLibrary.make()` takes a look. The Fight editor's **Look** section picks a preset, copies and pastes looks, and gives a move's look to all it holds; text fields with a list of choices are now menus there. MCP: `set_look` and `share_look` ops, `look` in `set` and on library moves, each move's look in `mds_fight_get`, and `mds_catalog move_looks`.
- **Acid spit is a spray:** four to seven bubbles, fanned out. `MDSMoveShoot`'s `spread` now also fans out lobbed shots.
- **Switch moves off to test a fight** (`MDSMove.enabled`): the fight skips a move that is off, with everything in it. The Fight editor has an on/off box on each node, **On / off** and **All on** buttons, and dims what is skipped. The checks list moves that are off, and warn when a whole fight or every move of a pick is off. MCP: `set` with `{enabled: false}`, and the `all_on` op.
- **Remove a move but keep what it holds:** the Fight editor's **Remove only it** takes out a move and puts the moves it held in its place. **Remove all** takes everything, as before. Deleting a node that holds others asks which. MCP: `remove` takes `keep_children`.

- **A move library and twenty combat styles** for the Fight editor ([docs/combat_styles.md](docs/combat_styles.md)).
  - **101 ready-made moves** (`MDSMoveLibrary.make(id, power)`) in ten kinds, from quick slashes and leap slams to beams, burrows and finishers, each built light, normal or enraged. There is also `random_one` (`MDSMoveLibrary.random_of(ids)`), which does one of the moves it holds at random each time and never the same one twice in a row. The Fight editor's **Move library** section adds them, and **Add as random** adds a random one of those selected.
  - **20 combat styles** (`MDSCombatStyles`): `style` on an `MDSMoveEnemy` gives it a light version, and on an `MDSMoveBoss` two to four phases that escalate (`twin_blades` calls a partner). The Fight editor shows a style read-only until Make editable, and **Start from a combat style…** puts one in as one undo step. `examples/combat_styles_demo/` has all of them.
  - **New moves:** `MDSMoveBeam` (a laser that aims or sweeps), `MDSMoveWave` (a shockwave along the floor, or walls closing in), `MDSMoveThrow` and `MDSReturnShot` (a blade that comes back), `MDSMoveOrbit` (shots that circle, then fly), `MDSMoveWind` (pushes or pulls the player, never through a wall), `MDSMoveTrail` (hazards left along a move's path) and `MDSMoveBurrow` (hunts under the floor, then bursts out). `MDSMoveShoot` adds `homing` and `homing_seconds`. The fight checks report a trail with no move and a wind with no force.
  - **Effects for every style** (`MDSFightFX`, set on a fighter as `MDSEnemy.fight_fx`): each style has its own shader effects and colors, such as fire for `ember_dervish`, lightning for `storm_herald` and void rifts for `void_sovereign`. Every move it does plays them: swings, dashes and flights, landing slams, shots, throws, beams, summons, gusts, zones going off, vanishes, guards, roars, and the hits themselves, its touch included. Its zones, marks and shots are drawn in its glow. `MDSMoveCue.play_fx` turns a cue's off. A fighter without `fight_fx` looks as before.
  - **MCP:** `mds_catalog` lists `combat_styles` and `move_library`. `mds_fight_edit` adds `op: from_style`, and its `add` takes `move: {library: id}` or `move: {random_of: [ids]}`.
- **Character animations** for the player, enemies and bosses (`MDSCharacterAnimations`, in `MDSPlayer.animations` and `MDSEnemy.animations`): **Set up animations...** in the inspector and **Animations...** in the Fight editor import spritesheets and give each state, kind of move, single move and player attack an animation. A missing one shows the nearest there is. **Fit** stretches one to its move or attack. Without animations every character keeps its built-in drawing.
- **A phase's `enter_animation` plays on an `MDSMoveBoss`** (it was ignored), and the Fight editor shows it. The fight checks warn about a move's `animation` the fighter doesn't have. `MDSAttackController.spell_cast` tells of spells.

- **Drawing like MetSys on the non-linear map**: the Map tools' **Drawing** list switches the tools between **MDS (free-form)**, as before, and **MetSys (map cells)**: cells a screen each, the Room tool's left drag drawing a box of cells and its right drag erasing them, the Gate tool's click on a cell's border putting a connected passage there (a door to nowhere on an outer wall) and a click again taking it out, Paint and Erase a cell at a time, rooms moved, resized and nudged by whole cells (`MDSWorldCanvas.DrawMode`, `set_draw_mode()`). Switching leaves the rooms already drawn as they are; the choice is kept per project in the editor, not in the world.

- **Room view: a Layers list**, at the top of the controls: a checkbox for each layer of the room, farthest first: Parallax background, Background effects, Background, Stamps (back), Terrain, Decor, Stamps, Foreground, Stamps (foreground), Foreground effects, Parallax foreground, Objects (the scene's other nodes) and Guides (grid, outlines, gate boxes, reachability). All and None show or hide them all (`MDSRoomLayers`).
  - **Solo** next to each shows that layer alone and points the tools at it: a tile layer's brush, the Stamps tool at that depth, the Effects tool at that depth. Clicking it again gives back the layers as they were. The guides stay as they are.
  - **Only the view changes**: a hidden layer can't be picked or selected, and nothing is saved hidden (not in the scene, not in undo). The checkboxes are remembered per project. They replace "Show the area's weather" and "Show the backgrounds".
  - **Save writes only the ticked layers**: the scene has nothing of the unticked ones, so the game, Play from here and Godot's 2D editor show only what is ticked (`MDSRoomPainter.save_layers`). The unticked layers are kept beside the scene in `<room>.mds_hidden.tres` (`MDSHiddenLayers`) and come back when the Room view opens the room again, also after a restart; saving them ticked writes them into the scene and removes the file. Unticked effect or parallax layers turn the room's weather of that depth, its parallax (or just its foreground) and animated background off in the world; ticked and saved again, the room's own values return (`MDSRoomLayers.apply_to_world`). The Room view previews them either way.
- **Effects in the background or the foreground**: `MDSEnvironmentEffect.depth` is Auto (the effect's own z, as before), Background (behind the room's tiles, z -12) or Foreground (in front of the tiles and stamps, z 26). The Effects tool has a Depth list for new effects and the selected one; a weather spec takes `depth=back` or `depth=front` (`fog(depth=back), rain`), and so does `mds_room_place`'s `settings`.
- **Effects only in the cave's open air**: weather, parallax and animated backgrounds and placed effects draw only inside the room's shape and off its Terrain tiles, fading out over a tile at the rock, in the Room view and in the game (`MDSCaveMask`; every effect shader multiplies by it). They no longer show over solid rock, past the room or in the notches of L-shaped rooms. `MDSEnvironmentEffect.clip_to_cave` off leaves one effect whole, `MDSWorldGame.clip_effects_to_cave` off all of them, and the Effects tool's "Only in the cave's open air" turns it off in the view. The mask follows the Terrain as it is painted.

- **Languages: the panel in Russian, Hindi and Tamil**, picked from a language menu: the language button (a translation icon and the language's code) in the tool panel's title row. The catalogs take any of the 50 languages planned (`MDSL10n`, `addons/MetroidvaniaDeveloperSystem/locale/`).
  - **The menu:** **Auto** follows the editor's language; the others are named in their own words and in English. The choice is an Editor Setting (`metroidvania_developer_system/language`), the same in every project, and applies at once without rebuilding the panel, so no map, undo history or unsaved room is lost. A text a language lacks shows in English.
  - **Catalogs:** `locale/mds.pot` holds every English string of the panel (about 1,300) and `locale/<code>.po` one language each, in Godot's own translation format, loaded by the panel's own translation domain. They are machine translations marked (beta) until a native speaker reviews them; `locale/README.md` says how to fix one or add a language.
  - **Tools and tests** (`tools/l10n/`, GDScript): `extract.gd` makes the template from the scripts, `sync.gd` hands out and takes in translations and rejects any that would break the panel (a lost `%s`, a changed BBCode tag, a `&&`); `tests/test_l10n.tscn` checks the language list, the template, every catalog and the switch.
  - **Not translated yet:** sentences put together in code (status messages with counts, the validator's issues), the Inspector, the MCP server and the game kit's text in games.

- **Skeleton caves**, a Cave shape of its own (`MDSCaveSkeleton`): a trunk and branches carved out of solid rock, from shafts crossing a few levels of passages, with chambers, halls, chimneys, loops and pillars. A seed changes the room's structure, not only its edges; the other Cave shapes and their seeds are untouched.
  - **Profiles** (`MDSCaveProfile`): the ranges a room should fall in and the widths its passages are drawn from, as numbers in a JSON file. **Tries** makes up to that many rooms and keeps the first inside them, **Variance** sets how far the draws stray.
  - **In the editor and over MCP:** the Room view has a Profile field, Tries and Variance for Skeleton; `mds_room_generate` takes `profile`, `tries` and `variance`, and `mds_area_generate_caves` the same inside `cave`.
  - **Rooms of any shape:** in L, T, U and curved rooms the cave is kept inside the outline and its statistics are per cell of the room; a merged room keeps a wall where its old rooms met, as Natural does; a short room (one screen tall) keeps more rows for the cave.
  - **Two more MCP tools, 95 in all:** `mds_cave_stats` measures rooms' caves (`MDSCaveStats`: open share, floor and ledges per 100 tiles, how thick and how varied the passages are) and `mds_cave_profile` writes a profile from rooms you like.

- **Stamps: a Random box and a preview of what a click places.**
  - **Random** in the Stamps tool (on, as before: any sprite of the category, 80% to 120% of the Size, flipped and tilted a little). Off, every stamp is the one sprite picked from the list that shows then, exactly at the Size, upright and not flipped. Generate cave's Stamps follow it (`stamps.random` and `stamps.pick` in the fills' `stamps`; the stamps sit where they would have sat).
  - **The stamp the next click places follows the mouse**, half see-through, and the click places that very stamp; nothing is placed by moving the mouse. It is hidden over a resize handle, with Shift (a click removes) and when the mouse leaves the room. The Effects tool likewise outlines the area an effect picked in the list would cover, and the Freeform tool marks where its first point would go. The Place tool's tiles and the brushes' outline, which already followed the mouse, now go when it leaves the room too.
  - **The cave shapes' Random box is now called Random turn**: it only turns the shapes, and was mistaken for the stamps' randomness.

### Fixed

- `MDSMoveRepeat`, `MDSMoveTrail` and `MDSMoveGuard` returned an untyped array from `get_children_moves()`, an error for any typed caller.

## [3.5.0] - 2026-11-07

### Added

- **MCP server** (`addons/MetroidvaniaDeveloperSystem/mcp/`, see the README): AI tools such as Claude Code can build with MDS, in GDScript with nothing else to install.
  - **One command for every client:** it works by itself with the editor closed, and hands each request to the editor when it is open and serving. Stdio and Streamable HTTP, speaking MCP 2026-07-28 and the earlier versions.
  - **All of the plugin, with 93 tools** ([docs/mcp_coverage.md](docs/mcp_coverage.md) lists them by feature): any class, resource or node by its exports, including a project's own classes; room notes, links, pins, layers, outlines, map images and MetSys maps; freeform shapes, Convert, Decorate and Trace; tile pieces, tilesets and gameplay objects; fights; Play from here.
  - **The first of them:** worlds, areas, rooms and gates; generating, painting and seeing rooms (`mds_room_ascii`, `mds_room_preview`); enemies' hits and hurts; the game scene; `mds_validate`, `mds_analysis`, `mds_room_check`, `mds_export`; `mds_batch`, `mds_undo`. Also resources and five prompts.
  - **Off in the editor by default:** the panel's new MCP section turns it on, per user and machine. Three permission tiers, paths confined to `res://`, writes kept out of `addons/`, a token and `Host` and `Origin` checks on loopback, an audit log, and no tool that runs code.
  - **Unsaved work stays:** undo by file snapshots, batches that put their files back when they fail, and refusal to write over a scene with unsaved changes (on Godot 4.6, every open scene counts as unsaved).

- **Fights made of moves** (`gameplay/moves/`, see the README): `MDSMoveBoss` and `MDSMoveEnemy` fight with resources put together in the inspector or in code, and can be inherited.
  - **Eleven actions:** wait, dash, leap, fly, vanish, strike, zones, shoot, summon, guard and cue. New nodes `MDSCombatZone` (warns, then hurts, or stays as a wall to cut down) and `MDSBossShot` (bounces, goes off on a fuse, can be knocked away).
  - **Patterns and conditions:** sequence, pick, repeat and parallel, with conditions, cooldowns and weights on every move, and reactions that cut in.
  - **Six recipes** (`MDSMoveRecipes`): `swooper`, `twin_swooper`, `showman`, `duelist`, `possessed_duelist` and `hanging_matriarch`. They are starting points with placeholder looks. `examples/boss_moves_demo/` has one arena for each.
  - **Bosses:** `MDSBoss.stagger_hits` and `stagger_time` make a boss reel after a number of hits (off by default), with a `staggered` signal and `phase_pause` for the pause at a phase change.
  - **Arenas:** `MDSBossArena.add_partner()` keeps a fight going until every partner has fallen. An arena now sets its boss's `arena` when the fight starts, if it has none.

- **Fight editor** (a third mode of the MDS panel, see the README): a graph of a fight, for `MDSMoveBoss` and `MDSMoveEnemy`, over the same resources.
  - **Editing:** add, move, reorder, copy and remove moves, with fields made from each move's exports, conditions, phases and the editor's undo history. Saved move files are written at once, and shared moves can be made separate.
  - **Recipes and code:** start from a recipe. Recipes and a boss's fight from a `@tool` script show read-only until made editable.
  - **Checks** under the graph, such as an empty pick or two phases that start at the same health.
  - **Live view:** a game running from the editor reports each fighter's moves, phase, health, cooldowns and flags through the debugger, and the graph lights up. `MDSMoveState` sends these only when the debugger is attached.
  - **Not done:** node positions aren't saved. See `docs/combat_moves_plan.md`.

### Fixed

- **Godot 4.6: the panel never ran its room geometry checks**, and each scan logged a script error. It called `EditorFileSystem.is_importing()`, which 4.6 doesn't have.

## [3.4.0] - 2026-10-18

### Added

- **Attack effects** (`MDSAttackFX`): thirty attack shaders in `gameplay/shaders/attacks/`, played once in the player's or the enemy's colours.
  - Ten swings: slash arc, crescent wave, thrust, overhead cleave, spin slash, claw rake, uppercut, ground slam, charge burst, dash streak.
  - Seven impacts: star, sparks, shockwave, ink splash, critical flash, parry flash, shield ripple.
  - Ten elements: fire, ice, lightning, poison, void, holy, wind, water, shadow bite, soul drain.
  - Three on the body hit: chromatic split, freeze, electrocute.
  - They play by themselves for the player's swings, every hit by damage type, and parries (`feel/attack_fx`). An attack can pick its own with `MDSAttackData.swing_fx` and `hit_fx`.
  - **Their colours can be set at every level:** each team's in the Project Settings (`fx/player_color`, `fx/player_glow`, `fx/enemy_color`, `fx/enemy_glow`), one effect's (`MDSAttackFX.effect_colors`), an attack's (`MDSAttackData.fx_color`, `fx_glow`), and one play's (`play(..., colors)`, `set_colors()`).
- **Enemies' hits and hurts** (`MDSEnemy`): `damage_type`, `attack_color` and `attack_glow` for their touch and shots; `hurt_particles`, `particle_palette` and `particle_glow` for what flies off them. `style_attack()` applies them to an attack of your own.
- **Combat effects demo** (`examples/combat_fx_demo/`): two arenas and six enemies with their own elements and particle palettes, and the player's colours set by a node of the game. A test plays it.
- **Hurt particles** (`MDSHitParticles`): thirty one-shot `CPUParticles2D` bursts that fly off whoever is hurt.
  - The kinds: blood, ink, sparks, metal, bone, dust, smoke, embers, ash, ice, snow, frost, electricity, static, poison, acid, void, shadow, holy motes, feathers, leaves, petals, slime, water, crystal, soul orbs, rock, sand, stars, heart shards.
  - **Colours:** one colour fading to a second, or a palette where each particle takes one colour at random. Embers, holy motes, leaves, petals, crystals, rock and stars have a palette of their own.
  - **Glow:** a strength (0 none, 1 glowing, more brighter), scaled for all of them by `fx/particle_glow`.
  - **Size:** `particle_size` on hurtboxes, attacks and enemies, `burst(..., particle_size)`, `set_particle_size()`, `MDSHitParticles.sizes` by kind, and `fx/particle_size` for all of them.
  - **Dropdowns:** `hurt_particles`, `hit_particles` and `damage_type` are picked from a list in the inspector (or typed).
  - **Set at every level:** one burst's (`burst(..., palette, glow)`, `set_palette()`, `set_glow()`), a hurtbox's (`particle_color`, `particle_fade`, `particle_palette`, `particle_glow`), an attack's (`particle_palette`, `particle_glow`), by kind from code (`MDSHitParticles.palettes`, `glows`), and the team colours.
  - The attack effects' glow strength is set by `MDSAttackData.fx_intensity` or `set_intensity()`.
  - They fly from every hit, picked by `MDSAttackData.hit_particles`, then `MDSHurtbox.hurt_particles`, then the damage type (`feel/hurt_particles`).
- **Gameplay Kit** (`addons/MetroidvaniaDeveloperSystem/gameplay/`, see the README): the gameplay half of a Metroidvania, plugged into `MDSWorldGame`.
  - **Hub:** `MDSGameplay` under the game holds items, currency, equipment, story flags, health and mana, saved with the game in `ext.gameplay` (versioned, `MIGRATIONS`). `MDSGameplaySetup` adds the input actions, collision layer names and settings a project lacks.
  - **Conditions:** `item:<id>`, `item:<id>>=<n>` and `flag:<name>` work in gate and barrier `requires`, objectives, dialogue and shops, and in the Progress tab. `MDSGateBarrier.consume_items` uses the items up; the map gate behind the open barrier still lets the player through.
  - **Player:** `MDSPlayer` (`gameplay/player/mds_player.tscn`) on `MDSStateMachine` / `MDSState`, tuned by `MDSMovementConfig` (coyote time, jump buffer, jump cut, apex gravity, corner correction, slopes, one-way platforms), with `MDSInputBuffer`. It is `Locked` while rooms change and sits on benches.
  - **Abilities:** `MDSAbilityData` and twelve ability states (double jump, wall jump, dash, air dash, slide, ledge grab, climb, swim, glide, grapple, ground pound, super attack) plus charge attack and parry, each only while granted. `MDSAbilityPickup`, `MDSAbilityPopup`, `MDSClimbable`, `MDSGrapplePoint`, `MDSSwimZone` (`MDSWater.swimmable`).
  - **World objects:** `MDSPickup`, `MDSHealthUpgrade`, `MDSManaUpgrade`, `MDSSlotUpgrade`, `MDSCurrencyPickup`, `MDSBreakable`, `MDSSwitch`, `MDSCheckpoint`, `MDSLoreTablet`, all persistent through MDS's stored objects or flags.
  - **Combat:** `MDSHitbox`, `MDSHurtbox`, `MDSHealth`, `MDSKnockback`, `MDSDamageInfo`, `MDSAttackController` (combos, up and down attacks, pogo, charge, spells, parry), `MDSProjectile`, `MDSHazard`. Hit-stop, `MDSRoomCamera.shake()`, a hit flash shader, rumble and `MDSDamageNumber` (off by default), each a setting. MDS's lava and steam vents hurt the player as they are.
  - **Enemies and bosses:** `MDSEnemy` with `MDSEnemyData`, `MDSDropTable` and `MDSPlayerDetector`; templates `MDSWalker`, `MDSFlyer`, `MDSTurret`, `MDSCharger`, `MDSAmbusher`; `MDSSpawner`. `MDSBoss` with `MDSBossPhase`s, `MDSBossArena` and `MDSArenaDoor`, using MDS's boss music and camera director.
  - **Items and economy:** `MDSItemData` and its effects (`MDSHealEffect`, `MDSMaxHealthEffect`, `MDSManaEffect`, `MDSBuffEffect`), `MDSEquipmentData` charms, `MDSShop` and `MDSShopInventory`, currency, `MDSCorpse` (the death penalty), `MDSLevelCurve`.
  - **Dialogue:** the text comes in letter by letter (`MDSTextRevealLetters`, with a beat after punctuation), word by word (`MDSTextRevealWords`), at once, or in a style of your own (extend `MDSTextReveal`). Set it per line, per conversation or on the box, and the player's **Text speed** option (Slow, Normal, Fast, Instant) scales it. Lines `from_player` are the player's, named and pictured on the right. The other side is named after who speaks (`get_dialogue_name()`). `MDSDialogueTrigger` puts a conversation on any object (interact or touch, once, a condition, story alternatives; in the Effects tool's Gameplay Objects), and bosses say a `defeat_dialogue` as they fall.
  - **NPCs and UI:** `MDSNPC`, `MDSDialogueData` / `MDSDialogueLine`; `MDSHud`, `MDSToast`, `MDSPauseMenu` (Map, Inventory, Equipment, Journal, Bestiary, Options, Quit), `MDSInventoryScreen`, `MDSEquipmentScreen`, `MDSShopScreen`, `MDSDialogueBox`, `MDSTitleScreen` (3 save slots), `MDSOptionsMenu` and `MDSOptions` (volumes, rebinding, display, game speed, assist mode, shake and flash, camera motion, text size, glyphs, toggled glide), `mds_gameplay_theme.tres`.
  - **Editor:** Create game scene builds the kit's player, hub and UI (**Include gameplay kit**, on by default). The Room view's Effects tool has **Gameplay Objects**. New Issues checks: an ability pickup without data, an item no pickup grants, a boss arena without a boss or doors, a boss whose name differs from its room's. A jump-arc preview for `MDSMovementConfig` (`MDSMovementInspectorPlugin`), and debug keys F1–F7 (`MDSGameplayDebug`).
  - **Demo:** `examples/gameplay_demo/`, 12 rooms in two areas: double jump, the Warden, dash, the red key, the bridge switch, wall jump, the ending. Its rooms are built by MDS's own tools (Convert to freeform, Decorate freeform) with the Mossgrove and Sunken Gardens packs, and `build_gameplay_demo.gd` builds them again. Each ability is needed where the route says, and its test plays the whole route with simulated input.
  - **Tests:** `tests/test_gameplay_*` (conditions, save, movement, abilities, world objects, combat, enemies, boss, analysis, death, economy, player in a game, scene tools, demo).

- **Full view** (tool panel > View): every room of the layer where it is on the map, at its real size, with its scene. Each room's outline is in its area's color, with its name, its gates and the area names. It works on an empty world too.
  - **Draw rooms first:** Rectangle, Ellipse, Polygon and Curvy draw outlines at the rooms' real size, showing the paint cells they will take. **Generate map** makes them rooms on the map: one room each, or split into rooms with doors like a generated area, in a new area, none, or one of the world's. The rooms keep the outline's curves, and get doors to what they touch. **Caves too** makes their scenes and caves as well. One Ctrl+Z takes it back to the outlines.
  - **Rooms tool:** select rooms and outlines (click, Ctrl or Shift+click, a box), move them (rooms by paint cells, stopping against others, with doors where they touch), delete them, nudge them with the arrows. Ctrl+Z / Ctrl+Y undo on the map. A double-click, **Edit selected** or **Room view** edits the rooms selected in the Room view.
  - **Generate area** drags a box for the Generate area dialog.
  - **Painting:** a press in any room with a Room painting tool edits it, making a scene for it when it has none. Each room keeps its changes and undo, **Save** saves them all, and **Generate all** / **New variation for all** make caves in the rooms selected, or all of them.
  - Scenes dropped on it become rooms where they were dropped.
  - Big worlds open at once. Zoomed out, rooms show their pictures (read from the shared cache off the main thread, or drawn in the background the first time) and no scene. Zoomed in, the scenes of the rooms in view come in a few a frame, nearest the middle first, at most 40 at once, and rooms the view leaves let go of theirs.
  - Map: right-click a room > **Show in the Full view**.
  - In code: `MDSRoomSketches` (outlines kept in the world file as `"sketches"`, and `generate()`), `MDSRoomView.open_full()`, `MDSFullViewTools`.
- **Parallax foregrounds:** `MDSParallaxBackground.foreground` puts layers in front of the room and the player that move faster than the room: `foliage` (also hanging from the top edge), `cave_rocks`, `ruins`, `mist`, or your own `foreground_layers` (`MDSParallaxLayer.hang` hangs one from its line). They draw over the room's foreground and are see-through in the editor. Specs take them (`parallax(preset=misty_forest, foreground=foliage)`, `preset=none` for a foreground alone), and the Parallax fields' **+** menu has them under **In front of the room**.
- **Several rooms in the Room view:** an area, or the rooms selected on the map, show together where they are on the map. One is edited and the others show around it, dimmed.
  - A click in another one edits it, and the press goes on there. Each keeps its changes and its own undo meanwhile, and painting stops where another room starts.
  - **Save** saves them all, **<** and **>** go from one to the next, and **Generate all** / **New variation for all** make caves in every one, joined at their doors.
  - Changes made in the editor to any of their scenes show too.
  - In code: `MDSRoomView.open_rooms()`, `activate_room()`, `generate_all()`.
- **Several rooms selected on the map:** Ctrl+click adds a room or takes it out, Ctrl+drag on empty space selects a box of them, Ctrl+A selects all of the layer's and Esc none.
  - Dragging one moves them all: they stop against other rooms and get doors where they touch. The arrows nudge them and Delete deletes them, each with one undo.
  - Right-click: **Edit the N rooms in the Room view**, **Merge the N rooms into one...**; for the room's area, **Edit area X in the Room view** and **Merge area X's rooms into one...**.
  - In code: `MDSWorldCanvas.get_selected_rooms()`, `select_rooms()`, signal `selection_changed`.
- **Merge rooms:** rooms of the map become one (`MDSWorld.merge_rooms()`).
  - The kept room keeps its id, scene and settings; the others' rectangles, curved outlines and outer gates join it, renamed where a name is taken.
  - Gates, links, the start room and objectives that named them name it. The gates between them go, kept as doors between its parts.
  - Options: bring their scenes' tiles, items and nodes into its scene where they were (`MDSWorldSceneTools.combine_room_scenes()`, `prepare_merged_scene()`); generate its cave, with walls where the old rooms met and openings at their doors, and a variation of it; open it in the Room view.
  - Generate cave keeps those walls in merged rooms (the **Merged walls** option; `fills.parts`), and paths reach each old room through its doors.
- **Import map image** (World menu, a picture dropped on the map, or right-click on empty space): a picture of a map becomes rooms, areas and doors. That can be an MDS or MetSys export, another tool's map, a drawing or a screenshot (`MDSMapImageImporter`, `MDSMapImportDialog`).
  - The grid is found by itself, across and down on their own, or set by hand. Colors become areas, and wall lines part rooms.
  - Gaps in walls and gate markers become connected gates, and rooms no door reaches get one.
  - A preview shows what it found, and one undo takes it back.
- **Map image exports have a sidecar** (`<png>.mdsmap.json`) that says where the grid is, so Import map image puts the rooms back exactly where they were.

- **Machinery backgrounds** (`MDSMachineryBackground`): giant machinery far behind the room, soft and out of focus, one kind at a time, fixed in the world and moving by time alone: neither the player nor the camera moves them. They are laid out over the room in screen-sized cells.
  - **Gothic (20)**, for Castlevania-style castles: giant wheels, clockwork, clock faces, pendulums, bells, chandeliers, rose windows, hanging chains, candelabra, winches, spiked rollers, hourglasses, organ pipes, banners, astrolabes, torches, windmills, swinging axes, saw blades and castle spires.
  - **Sci-fi (20)**, for Metroid-style stations: turbines, reactor cores, gyro rings, pistons, energy conduits, radar dishes, holograms, ringed planets, robot arms, drills, tesla coils, exhaust fans, bio pods, specimen tanks, data streams, laser sweeps, warp portals, crystal pylons, press hammers and cargo lifts.
  - Each machine has its look and layout: hanging, standing, spread about, or one big one in front.
  - Background fields take `clockwork`, `turbines(count=8)` or `storm_clouds, castle_spires`; the **+** menu lists them.

- **Benches** (`MDSBench`): save points to rest on, after Silksong's benches.
  - An iron bench with a cushion and a lantern that flickers and lights it, motes drifting up, all drawn by a shader.
  - **Up** at it sits the player down: held still, healed, the game saved. The bench glows, threads of light rise and a ring of light spreads out.
  - Place it from the Room view's Effects tool.
- **Saving and continuing** in `MDSWorldGame`:
  - `save_game()` writes `save_file`; `load_on_start` continues from it on the bench it was saved at;
  - `return_to_save_point()` takes the player back after dying;
  - `new_game()`, `has_save_game()`, `load_game()` and `delete_save_game()` cover the rest;
  - new signals: `game_saved` and `game_loaded`.
- **The map remembers:** the exploration file keeps the benches found too, and a restarted game's map shows every room explored, also after the last save.
- **Minimap:** `MDSWorldMapView.follow_player`, with `view_span`. The map also marks benches, the last one rested on brighter. Created game scenes get a minimap and save files named after the world.
- **Big room scenes explained:** a room's scene over 512 KiB (Godot's editor then warns that it is "large on disk") makes the Room view say what is in it, when it opens or saves it. It lists the layers, the biggest first, and marks the hidden ones, whose tiles are saved all the same (`MDSRoomPainter.size_note()`).
- **Clear background** in the Room view, beside Fill background.
- **Big scenes are shown in sight:** a room's scene over 512 KiB makes the Room view show why, in orange above Generate cave.
  - With hidden layers to blame, **Clear hidden tiles** shows there too: it removes the tiles of the tile layers hidden in the scene (they never show) and saves. Ctrl+Z brings them back.
  - In code: `MDSRoomPainter.hidden_tiles()` and `MDSRoomView.clear_hidden_tiles()`.
- **Resize handles** in the Room view: eight of them, on the corners and the middles of the sides (left, top, right, bottom and the four corners).
  - They are on what the Select tool selected, on what the Place and Stamps tools placed last, on the Freeform tool's shape and on the selected effect (which had only a corner).
  - Dragging one moves its sides and the opposite ones stay. Shift on a corner keeps the shape; Snap to tiles puts the sides on the grid. The cursor shows which way a handle resizes.
  - Stamps, pictures and free tiles scale, freeform shapes scale their points, and grid tiles become scaled free tiles. A steam vent keeps its feet put.
  - In code: `MDSRoomCanvas.resize_selection()` and `resize_effect()`.
- **The Room view follows the editor:** changes made to the room's scene in Godot's editor show in the Room view a moment later. That covers nodes moved in the 2D editor, tiles painted there, settings changed in the Inspector, and nodes added or deleted.
  - It works from the scene open in the editor, changes not saved yet included.
  - The Room view's own changes not saved yet stay, merged tile by tile and item by item. Where both changed the same one, the editor's wins. Undo still undoes only the Room view's own changes.
  - Saving takes in the editor's changes first.
  - The Room view's items are changed in place and never leave the tree. The Inspector keeps what it shows, its sections unfolded as they were, and a change in the editor never takes it over. A click on the selected effect shows it in the Inspector again.
  - In code: `MDSRoomView.sync_from_scene()`, `MDSRoomPainter.open_packed()`, `rebase_onto()` and `merge_states()`.
- **Machinery backgrounds follow the camera when asked:** `scroll_scale` (1 by default: fixed in the world; less is farther away; 0 stays on the screen) and `follow_camera` (cover the whole view in the game; off by default), as on the other backgrounds.
- **Creatures each on their own:** `MDSCreatures.movement` is **Swarm** (as before) or **Individual**. Individual makes bees, wasps, lumaflies, small birds, firebirds, glowfish and crows wander apart, each to places of its own in its own direction and at its own pace, instead of moving as a swarm, flock, school or circle. The Animated bg fields' **+** menu has **Each on its own** (`bees(movement=individual)`), and `is_individual()` says whether they do now.
- **Outdoor and Arena rooms:** Generate cave's **Style** has two that aren't caves (`MDSOpenLayouts`), for the Room view and the Full view, Generate all and New variation.
  - **Outdoor** is an open world's surface: open sky over rolling hills, pits and floating ledges, no ceiling, and open sides where another room goes on. Its grounds meet the neighbours' at the shared edges, and the sky is kept clear of background tiles.
  - **Arena** is a fight room: a flat floor, walls, a ceiling, and mirrored platforms in tiers.
  - `MDSCaveShapes.STYLES` gains `outdoor` and `arena`, and `is_open()` is new.
- **Light:** the starter tileset has a `daylight` palette (`MDSTilesetFactory.PALETTES`, `DAYLIGHT_PATH`, `get_or_create(path, palette)`). There is a bright 2.5D style, `MDSDepthStyle.DAYLIGHT`, and World settings has a **Bright daylight** button and **Brightness** (`MDSWorldGame.brightness`, `apply_brightness()`).
- **Open world demo** (`examples/open_world_demo/`): Outdoor meadows, a cave under them and an arena, streamed, in 2.5D daylight.
- **Open worlds:** `MDSWorldGame.stream_rooms` keeps the rooms around the player loaded, in place beside the room it is in (those within `stream_margin` px), loaded in the background as it goes and freed far behind.
  - Walking into one makes it the current room with nothing reloaded and the player going on as it was. Gates on the side it shares with the room are walked through.
  - The camera looks across the room and the rooms it touches (`get_camera_bounds()`, also for `MDSRoomCamera`).
  - Each has its 2.5D, and its nodes get their own room's `object_id()`. `MDSRoomDresser` dresses them as they come, each room once.
  - New: `streamed`, `room_streamed`, `get_stream_neighbours()`, `is_stream_ready()` and `clear_streamed()`.
- **Caves of shapes.** Generate cave, New variation, Generate all and New variation for all (Room view and Full view, and Generate caves for an area) can carve the cave's open space as one or more shapes instead of growing it from the room's outline: **Cave shape** T, U, H, L, Cross, Ring, S, Freeform or Mixed, turned 0°, 90°, 180°, 270° or at random, several to a room (joined by tunnels), as wide as asked. Their edges are rough rock, their tall parts get ledges to climb, and the room's gates still reach each other both ways (`MDSCaveShapes`, the fills' `cave`).
  - **i**: a shaft with a round chamber over it, joined by a narrow neck.
  - **Any angle**: turned 0° to 359° clockwise (45° slants a shape, made smaller to stay in its room), or each shape at random. Right angles turn as before.
  - **Several picked**: tick the shapes, and they are shared out among a room's shapes, each at least once when there are as many, in a new order each generation.
  - **Style: Linear**: straight walls and flat floors, the shapes' tall parts smooth walls the player wall-climbs (no ledges). `MDSRoomPainter.climb_reach()` and the gate checks take `wall_climb`, so a linear room's gates count as joined by climbing.

### Changed

- Waterfalls, hot water falls and lava falls fall straight. Their sides are straight and their streaks run in straight lanes; the lava's crust rides down in straight strands. There are no ragged sides, bulges or curves any more.
- `MDSWorldGame.save_file` (`user://mds_save.json`), `exploration_file` (`user://mds_exploration.json`) and `load_on_start` are on by default. Clear the paths to turn them off.

### Fixed

- **A room dragged in the Full view takes its tiles along.** An L, T or U room's tiles show only inside its rectangles (a mask), and the mask stayed where the room was: dragged, only its outline moved and its tiles were cut away. The mask now moves with the room.
- **Extend works on several rooms at once.** With rooms selected (Ctrl+click, also in the Extend tool), the box drawn is shared out among them: each extends with the part nearest to it, shown while dragged, in one undo step (`MDSAreaTools.split_extension()`, `MDSWorldCanvas.extend_rooms()`). It extended only the room clicked last.
- **Merge rooms from the map's tool panel or Ctrl+M**, not only the right-click menu. One room selected merges with the rooms it touches (of its area); rooms that touch none of the others selected are named and not merged (`MDSAreaTools.apart_from()`, `touching()`, `rooms_touch()`; `MDSWorldCanvas.merge_selection()`, `merge_requested`).
- **Rooms and scenes drag smoothly in the Full view.** Rooms moved with the Rooms tool, and scenes dragged in from the FileSystem dock, jumped from paint cell to paint cell. They now follow the mouse to the pixel, stop flush against other rooms and slide along them (`MDSAreaTools.slide_rects()`), and a scene dropped lands where it was shown (`MDSWorldSceneTools.place_scene(..., exact)`).
- **Big maps are quicker** (a Silksong map imported as 736 rooms):
  - The Issues tab's overlap check compared every pair of rooms: 3.1 s on every change of the map, now 0.1 s.
  - The world map draws its rooms, gates and names once and moves them when it pans: a pan took 150 ms, now 11 ms. Zoomed in, only the rooms round the view are drawn; outlines go on the screen in one step each.
  - Import map image: that map reads in 2.5 s instead of 5.4 s (no array made per pixel, each area traced in its own box, the grid search a third quicker) and goes on the world in 0.5 s instead of 1.8 s (joining the parts of a map apart: `MDSAreaTools.passage()` looks out from the rooms instead of at every pair of cells).
- **Import map image reads maps drawn with no grid**, like a Hollow Knight or Silksong map. Such a map gave a few blocky rooms on a 32 px guess, lost whole areas whose fill is darker than the ink level (a dark blue area was taken for walls), and dropped thin corridors. With no grid found, or with **Rooms: Drawn map: a shape per area**, each area is now its shape: its flat fill with its outline, areas told apart by color even where they touch, names written beside them left out. It lies on the paint cells it covers (**Drawn map: cells across**) and is split into rooms with doors, the rooms keeping the area's traced outline. Areas that touch get a door, parts apart a short passage, so the whole map can be walked (`MDSMapShapes`). A Silksong map of 2000 x 1486 px reads in about 5 s into 49 areas and 736 rooms in one piece. The preview draws a drawn map's small cells, doors and dark colors so they can be seen.
- **Generated caves can be crossed and backtracked, room to room and area to area.** A check that walks every door of every room (`tests/test_backtracking`) found Generate all and New variation for all leaving a player stuck in about half the doors of a generated world:
  - **Doors in a floor or a ceiling** were a bare shaft fourteen tiles deep: a player could drop through and never climb back. Their doorways now have ledges, half the doorway wide, on alternate sides (`MDSRoomPainter.door_ledges()`). The ledges sit on rows of the world's grid, so the room above's and the room below's make one climb. A room entered by dropping in through a ceiling gate gets a way back up to it, a dead end's too.
  - **Rooms whose outline on the map comes apart** (two shapes, or a neck pinched shut on the tile grid) had gates in parts no path joined. The parts are joined through the room's rectangles (`joined_pieces()`). A room still too narrow for a climbable path is generated again, its shape widened into its rectangles. A gate whose way in fell outside a slanted outline looks a little further in or to the side.
  - Ledges, the ground kept under side gates and shafts no longer land on the tile a player arrives on or across another gate's doorway. Doorways cleared past a room's outline count as part of the cave.
  - **Areas next to each other** had no door between them. Generate all now joins the rooms it makes caves in: a door where they touch, a passage (a new room, straight or L-shaped, `Passage_01`) through the free cells where they don't (`MDSAreaTools.link_apart()`, `pieces()`). One Ctrl+Z on the map takes them back.
  - The few rooms too thin on the map for a path (one paint cell high with a pocket) are named in the status bar, with what to change (`MDSRoomPainter.paths_joined`).
- **Generate cave and New variation in the Full view work on the rooms selected** (the Rooms tool). They did nothing unless a room was being edited.
- **Scenes dropped in the Full view take the shape of their room.** A scene became one rectangle, its terrain's box (or the default room size when it had only pictures), wherever the mouse was, over other rooms too. Its room is now the paint cells it covers: its MapBounds guides, else the cells its terrain is in and closes in (a cave's hollow), not its box's empty corners, so an L stays an L, else what its pictures cover (`MDSWorldSceneTools.footprint()`). Dragged over the Full view, that shape shows where it will go. Over rooms it stays against them, sliding along them, never over one, and a cell away from one it goes against it. Over a room without a scene, that room is shown, which it fills. Dropped, it is a room there, and its gates are connected to the gates facing them in the rooms it touches (`join_placed()`); the status bar names the rooms it touches with no door. On the map, a scene dropped on rooms goes to the nearest free place.
- **The 2.5D preview works in the Full view**, for every room shown. It needed a room being edited, and showed that one alone.
- **A barrier that needs `boss:<name>` opens when the boss falls.** It opened only when its room loaded again.
- **The camera director no longer reports a negative `Rect2`** when the view is smaller than its on-screen inset (a headless run framing a boss).
- **Decorate freeform's ceiling corners hang from the ceiling.** The foreground mass looked for the ceiling upward from the middle of the room, 200 px in from each side: starting inside rock (a column, a thick wall) or under a ledge, it took that for the ceiling and hung from above the room all the way down to it, over doorways, ledges and open room. It now finds the ceiling's underside going down from the room's top (ledges aren't ceilings), follows it, and stops where the ceiling ends or steps, and short of doorways, objects, ledges and the room above them.
- **Generate caves for an area from the map works again.** With the Room view closed, it stopped before generating anything.
- **Saving one room in the Room view says it saved.** It went on to say "Could not save … (error 0)".
- **Players write their own pins on the pause menu's map:** a click on the map, or **Pin where I am**, opens a box (`MDSMapPinEditor`) for a **Title**, a **Description** and a kind; **OK** puts the pin, **Cancel** / Esc doesn't. A click on one of the player's own pins opens it to be changed or removed (**Remove**); the game's markers only show. Esc puts the box away rather than the menu, and the tabs wait while a pin is written. Player pins carry `player: true` (`MDSWorldGame.is_player_marker()`), and `pin_player_position()` takes a description.
- **Markers on the map with a title and a description:** `MDSWorldGame.add_map_marker(where, kind, title, description, options)` marks a place (a world position, a node, or a room) on the game's maps, and `mark_boss_room()`, `mark_locked_door()` (saying what the gate needs), `mark_key()` and `mark_quest_target()` (one id, moved as the quest goes on) do the usual ones. Each kind has its icon in a badge: pin, boss (skull), locked_door (padlock), key, quest (star), danger, treasure, note, and kinds of your own (`MDSWorldMapView.define_marker_kind()`, with an icon or a texture); a marker can have a color and icon of its own. Pointed at (the mouse, or the middle of the map on a gamepad), its description shows in a box (`show_marker_info`, `marker_focused`, `focus_pin()`). They are kept and saved like the pins below, descriptions and looks too.
- **The pause menu's map zooms out below the whole map** (`min_zoom`, a quarter by default), the map small in the middle; zoomed out, only the marker pointed at shows its title.
- **Pins on the map while playing:** `MDSWorldGame.add_map_pin(world_pos, kind, label, id)` puts a pin on the map: the player's own, a quest's goal (the same id moves it), a danger. `pin_player_position()`, `remove_map_pin()` and `clear_map_pins(kind)` are there too, and `map_pin_added` / `map_pin_removed` tell when pins change. The game keeps them like the explored map (in the exploration file at once, and in the save) and shows them on its maps as flags in their kind's color, with their labels (`MDSWorldMapView.pin_colors`). On the pause menu's map a click puts a pin and a click on one of the player's own takes it away, and **Pin where I am** pins the player. A map of your own takes clicks with `pins_editable` (`pin_requested`, `pin_clicked`). The editor's World map shows the last playtest's pins with the rest of what it explored.
- **The pause menu's map zooms and moves** (`MDSWorldMapView.zoomable`): the mouse wheel zooms around the mouse, and so do `map_zoom_in` / `map_zoom_out` (RT / LT, = / -), up to `max_zoom`. A drag or `map_pan_*` (the right stick, I J K L) moves it, never off the rooms. It opens on the player. Marks and pins keep their size, and clicks put pins where they point at any zoom. The six new actions are in `MDSGameplaySetup.ACTIONS`, so the Options menu rebinds them.
- **Explored rooms have a marker on the maps.** The game's map (`MDSWorldMapView`) puts a check mark on each room explored (`show_explored_marks`) and a pin where the player is (`player_marker_color`), instead of a small dot. On the editor's World map, **Show on map... > Explored in the last playtest** shows what the last playtest explored: check marks on the rooms explored, the others dimmed, the benches found and a pin where the player was (`MDSWorldGame.read_exploration()`). The exploration file now says which world it belongs to and the room the player is in, and is written as each room is entered.
- **The Full view shows the tileset in the tile palette and the fills.** With no room edited, the tile palette was empty and so was the Fill list. Both now show the rooms' tileset (`room_tileset`), and tiles picked there become the Terrain brush's fill (`MDSRoomPainter.for_tile_set()`).
- **The Full view no longer hangs on big worlds.** Zoomed out to fit, it loaded every room's scene in one frame (1.7 s for 141 rooms), and each pan went through every scene's nodes again (100 ms). Asking whether each room's scene file is there was a file system call per room per frame: `MDSWorld.get_scene_path()` now remembers the answer for a couple of seconds, and forgets it as the world changes (`scene_file_exists()`). Opening that world now takes 90 ms, its worst frame 60 ms, a pan 11 ms.
- **No crash on quitting after room pictures were drawn.** `MDSRoomPictures` saved pictures on worker threads in script functions nobody waited for, and Godot crashed on quit. The saves now run an engine method, keep their image until it is saved, and are waited for as the Room view and the pictures node leave the tree.
- **Rooms shown together no longer hide each other.** Generate cave fills an L, T or U room's whole box with rock, and its rock in the notches covered the rooms there. Such a room's tiles now show only inside its rectangles, and the rest of it goes under the other rooms.
- **Only the view shown has its button pressed** in the tool panel's View section.
- **Links follow their gates.** Renaming or removing a gate left a link's gate end (`a_gate`, `b_gate`) naming the old gate.
- **Tilesets no longer embed images.** Godot writes an image embedded in a `.tres` out byte by byte, so the starter tileset was 850 KiB of text.
  - The starter tileset's atlas is now the PNG next to it (linked in the editor, packed without loss elsewhere), and the solid colors' tile is packed.
  - A tileset made by an older version is mended when a room opens with it: images of 64x64 or more become PNG files next to it, smaller ones are packed. Its tiles stay the same; a starter tileset with a sheet added went from 916 KiB to 70 KiB.
  - A packed image in a tileset loaded outside the editor (tests, tool scripts) lets go of its data. It is packed again before the tileset is saved, so it is never saved empty.
- **`follow_camera` off stops following the camera.** Unticked, creatures still moved with the camera, and so did animated backgrounds and parallax layers: it only kept them to their rectangle.
  - Off, every background now lies on its rectangle, fixed in the world: the camera moves nothing, whatever `scroll_scale` says. That covers animated backgrounds, creatures, parallax backgrounds and machinery.
  - Creatures not following the camera live all over their rectangle, and their size is in screens of the game's height (`MDSEnvironmentEffect.screen_height()`).
  - Vignettes darken the screen's corners, wherever the camera is.
- **Animated backgrounds and creatures move at the right pace with the camera.**
  - Their drift was measured in 648 px units, so it was only right in a view 648 px high at zoom 1. With another window size, a stretched view or a zoomed camera, they slid against the room.
  - Their drift is now measured in the view's height, so at `scroll_scale` 1 they are fixed in the world and at 0.5 they move half as fast as the room, whatever the view.
  - A test renders all four kinds of background and measures it.
- **No empty screen after a room change.** The room camera glides between the camera zones of an irregular room (`zone_blend_time`). A player who moved into another zone and went through a gate before that glide ended (down a hole from a room's lower part, often the first time) arrived in the new room with the camera still on the old one. The glide kept setting the old room's limits over the new room's, so the screen showed the old room, unloaded: nothing. `MDSRoomCamera.enter_room()` now ends any glide first, and zones don't change while the game changes rooms.
- **Going up into the room above, through a hole in its floor, works.** Coming up through a `bot` gate, the player arrived over the middle of the hole with nothing pushing it sideways. It rose, fell straight back through the hole, and landed in the room below again; a room was unreachable from below. It is now set down at the rim of the hole, on the nearest floor beside it (`MDSWorldGame.land_beside_holes`, `ledge_beside()`), and keeps its hop.
- **A gate entered just after arriving is no longer lost.** Gates are ignored for a moment after the player arrives (`gate_cooldown`). One gone into meanwhile, a hole dropped back into, was ignored for good, and the player fell out of the room forever. It is now taken once the cooldown ends, if the player is still in it or went through it.
- **Generate cave and New variation move the gate nodes onto the new doorways.** The gate nodes kept their old places and sizes, half a tile or more off the openings the cave carved. Each `MDSGate` now goes to its opening's middle on the room's edge, its collision box across it (128 x 48), as part of the generation's undo step. The Room view draws the gate boxes and names the map gates with no node. In code: `MDSRoomPainter.gate_openings`, `fit_gate_nodes()`, `gate_boxes()`; `MDSGate.get_opening_size()`.
- **Stamps and effects keep their names through undo.** Undone, they came back nameless, and were saved as new nodes named `_Sprite2D_…`.
- **Erased tiles are no longer saved.** A tile layer outside the scene tree keeps erased cells, and the cells its data replaced, as empty entries until it updates. Room scenes saved by MDS kept every tile they ever had, and never shrank. `MDSWorldSceneTools.repack_safely()` drops them (`drop_erased_cells()`).

## 3.3.0 (2026-10-13)

### Added

- **Trace drawing has four ways to draw.** **Draw with** picks one:
  - freeform styles, as before;
  - **solid colors**: shapes filled with the drawing's own colors, or ones you pick;
  - **tiles**: each color paints the room's grid with a terrain, tiles of a kind, palette tiles from a spritesheet, or solid tiles of its color;
  - **the drawing itself**, kept as it is drawn (`MDSDrawing`). It is split into pictures behind the terrain, at its depth and in front, with its paper cut out by a shader. **Collision for its terrain** gives it invisible freeform shapes that follow the drawing, like `CollisionPolygon2D`; platforms get one-way ones.
  - Replace the last trace replaces traced tiles and pictures too.
  - The room remembers how it was traced.
- **Turning palette tiles** anywhere from 0 to 360 degrees, and mirroring them.
  - The brushes paint them on the grid at the nearest right angle; the pattern and the tiles' collision turn with them.
- **Place tool:** puts the palette's tiles anywhere in the room, off the grid, at that angle.
  - These free tiles are small `TileMapLayer`s in the scene's `Tiles` node. They draw and collide like their layer's tiles, and Check room sees them.
- **Select tool:** select grid tiles, free tiles, stamps, pictures and freeform shapes. Click them, Shift+click to add, or drag a box.
  - Drag the selection to move it by pixels, or by whole tiles with **Snap to tiles**. Grid tiles moved off the grid become free tiles; **To grid** puts them back.
  - **R** / **Shift+R** turn the selection, the arrows nudge it, and **Delete** removes it.
- `MDSRoomPainter`:
  - `add_tile_piece()`, `lift_cells()`, `merge_piece()`, `is_piece_on_grid()`;
  - `item_at()`, `item_outline()`, `add_drawing()`;
  - `flags_basis()` and `basis_flags()`, for tile flip and transpose flags.
- Invisible freeform colliders (a style that draws nothing) are outlined in the editor.

## 3.2.0 (2026-10-12)

### Added

- **Creature backgrounds for boss rooms** (`MDSCreatures`). Twenty kinds of glowing creature, one kind per background: bees, wasps, lumaflies, moths, butterflies, dragonflies, small birds, crows, bats, firebirds, spiders, beetles, centipedes, snails, crabs, jellyfish, glowfish, eels, owls and worms.
  - Drawn soft and out of focus; each creature's light lights its habitat as it moves.
  - They react to the player: activity, jolts, `startle()` and `excitement`.
  - They never collide or hurt.
  - Background fields take `bats`, `owls(count=3)` or `blood_moon, bats`.
- **Ten Silksong-style effects:** silk threads, will-o'-wisps, a gnat swarm, dripping water, hanging moss, swaying grass, cobwebs, void tendrils, incense smoke and forge sparks.
  - Grass and moss part around the player, tendrils reach for it, gnats gather around it, webs tremble and slow it, and sparks and tendrils can hurt.
  - New weather presets: `weavenest`, `bilewater`, `wisp_thicket`, `deep_docks` and `wormways`.
- `MDSEnvironmentEffect.body_points()` and `send_bodies()`, for effects of your own that react to bodies.
- Continuous integration: the test suite runs on Godot 4.6.1 and 4.7.2 for every push and pull request.

### Changed

- The editor tab is now **MetDevSys** (it was Map Dev).
- The addon folder has a README of its own, and the README's screenshots are no longer imported into the project (`docs/.gdignore`).

## 3.1 (2026-10-10)

### Added

- **Animated backgrounds** (`MDSAnimatedBackground`): twenty soft, out-of-focus shader styles (bokeh, aurora, nebula, deep water, storm clouds, a starfield, your own picture blurred...). Five are made for boss rooms: void pulse, blood moon, arcane vortex, infection and holy light.
  - Set per room, per area, for the boss rooms, or for the world.

### Changed

- The plugin's data took MDS names too: `mds_*` metadata and groups, `*.mdsworld.json`, `MapData.mds.json`, `mds_kind` and the `metroidvania_developer_system/*` project settings.
  - The old `idp` names are still read (`MDSLegacy`).
  - The Room view renames them in the scenes it opens.

## 3.0 (2026-10-08)

### Added

- **Environment effects**, by area or by drag and drop: dust storms, rain, lightning, snow, fog, embers, fireflies, falling leaves, light shafts, heat haze, steam vents, lava, waterfalls and water.
- Later 3.0 updates added parallax backgrounds, hot water and lava falls, and falling rocks.
- **Trace drawing:** a picture's colors become freeform shapes.
- **Parallax backgrounds** and a hybrid **area map generator**: curved and slanted outlines split into rooms with doors.
- Caves that follow curved room outlines, with paths between all gates, backtracking included.
- Whole areas can be moved with the Select tool.
- The room camera zooms between rooms.

### Changed

- Every class and node was renamed from `IDP*` to `MDS*`.

## 2.2 (2026-10-05)

### Added

- The nineteen feature briefs from Lost in the Sky:
  - safe saving and broken-tile repair;
  - 2.5D depth and a camera director;
  - room dressing and room checks;
  - convert to freeform, decorate and fill outside the room's shape;
  - room pictures, and more.

## 2.1 (2026-10-03)

### Changed

- Packaged as the **Metroidvania Developer System** addon (`addons/MetroidvaniaDeveloperSystem/`).

## 2.0 (2026-09-30)

### Added

- MetSys mode and the **non-linear** world map mode, with painting, analysis and a game runtime.
- Shape brushes, a spritesheet tile palette and a MetSys-style tool panel.
- The room camera, a detachable panel and safer room loading.
- Freeform terrain, stamps and a foreground layer.
- The Mossgrove asset pack.

## 1.0 (2026-05-17)

### Added

- **Interactive Dev Panel**: a map overview of a MetSys project, with:
  - save points, collectibles and teleporters marked on it;
  - zoom and fit to view;
  - export to PNG.
