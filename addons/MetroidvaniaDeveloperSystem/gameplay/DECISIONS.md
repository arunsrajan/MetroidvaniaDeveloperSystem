# Gameplay Kit: decisions

Choices made where the design spec (MDS Gameplay Kit, Oct 17 2026) is silent or contradicts
itself, closest to how MDS already behaves. Newest at the bottom of each section.

## Conditions and data

- **Ids are lowercase, words joined by `_`.** Item ids, flag names and ability names are
  normalised (`"Red Key"` is `red_key`), as MDS already does for requirements typed in the panel
  (`MDSAnnotations.parse_list`). `MDSGameplay.normalize_id()`.
- **`parse_condition()` keeps returning `[kind, target]`.** For `item:health_fragment>=4` the
  target is `health_fragment>=4`; `MDSAnnotations.parse_item_requirement()` splits it into the id
  and the count, so existing callers that expect two elements are unchanged.
- **Map gate `requires` understand every condition.** `MDSWorldGame._on_gate_entered()` used
  `has_ability()` for gate requirements; it now uses `is_condition_met()`, so `item:` and `flag:`
  (and `boss:`, `object:`) block map gates too. Bare names are abilities, as before.
- **Equipment lends abilities to conditions too.** `MDSWorldGame.is_condition_met()` treats an
  ability lent by equipment worn (`MDSGameplay.has_equipped_ability()`) as met, so a charm's
  ability opens gates and barriers while it is worn. It is never written to
  `MDSWorldGame.abilities`.
- **Barriers re-check on the kit's changes.** `MDSGateBarrier` listened to `ability_gained` and
  `room_loaded` only; it now also listens to `MDSGameplay.item_changed`, `flag_changed` and
  `equipment_changed`, else an `item:` or `flag:` barrier would only open on the next room load. It
  listens to `MDSWorldGame.defeated` too, so a `boss:` barrier in the boss's room opens when the
  boss falls.
- **The scanner counts grants.** `item:x>=n` needs `n` grants of `item:x`, and a scene's
  `grants` list is de-duplicated, so the scanner also records `grant_counts` (grant -> number of
  nodes). The analysis counts each room once per grant node.
- **"Required but never granted" matches grant keys.** The Issues check compared requirement
  strings with grant strings; `item:health_fragment>=4` is now satisfied by `item:health_fragment`
  grants and `ability:dash` by `dash` (`MDSAnalysis.grant_key()`).
- **`MIGRATIONS` is a static var, not a constant.** GDScript constants can't hold Callables.
- **Defaults:** the player starts with 5 health and 33 mana, mana full (the spec's save example
  shows 30 / 33); mana refills at benches.
- **`MDSGameplay.find(game)` only looks at the game's direct children** (and caches the result in
  the game's `mds_gameplay` metadata): the game calls it on every condition check.

## Setup

- **Setup runs whenever the editor starts, not only on enable.** `_enable_plugin()` is not called
  for a project that already had the plugin enabled, so `plugin.gd` runs
  `MDSGameplaySetup.ensure_input_actions()` and `ensure_layer_names()` in `_enter_tree()`. Both only
  add what is missing and save `project.godot` only when they did.
- **Special is V and grapple F.** The spec's default keys put special on A and grapple on S while
  also moving with WASD; A and S are WASD's left and down, so the action cluster keeps Z (jump),
  X (attack), C (dash) and takes V and F instead. Up (and W) is both move up and interact, as the
  bench expects.
- **A game run without the actions gets them at runtime.** A project made before the kit, a test or
  an exported game whose settings lack them: `MDSGameplaySetup.ensure_runtime_actions()` adds them
  to the running InputMap (never to the project).
- **Two more folders.** `MDSNPC` and `MDSShop` (an NPC) live in `gameplay/npc/` rather than
  `world/`, and the editor-facing `MDSMovementInspectorPlugin` and `MDSGameplayDebug` in
  `gameplay/editor/`.
- **Files changed beyond the spec's named hooks**, each only to add what the kit needs and with
  the old behaviour kept:
  - `scene_scanner.gd`: counts grants (`grant_counts`, for `item:x>=n`) and records the data of
    the new Issues checks.
  - `core/room_painter.gd`: `effects()`, `effect_at()` and `effects_at()` also return the gameplay
    objects the Room view placed (group `mds_gameplay_placed`), so their return type is `Node2D`
    instead of `MDSEnvironmentEffect`; environment effects come back as before.
  - `ui/room_canvas.gd`: places, selects and resizes the Room view's gameplay objects.
  - `world_panel.gd`: the Create game scene dialog with its **Include gameplay kit** checkbox.
  - `tests/run_all.gd`: unpauses the tree and resets the time scale between test scenes, so one
    scene's open menu or hit-stop can't stall the next. A scene still running after 300 s (real
    time) fails the run by name, instead of holding it until CI's 30-minute timeout.
  - `nodes/mds_camera_director.gd`: `on_screen()` is false in a view smaller than its inset (a
    headless run's) instead of reporting a negative `Rect2`, which a boss arena framing the boss
    did on every headless fight.

## Player

- **Gates see the player's layer.** The player body is on the `player` layer (3), and `MDSGate`
  areas only look at layer 1 by default, so `MDSGameplay` adds the player's layer to the collision
  mask of every gate that enters the tree. Enemies and the player pass through each other (they
  only touch through hitboxes), as in Hollow Knight.
- **Interactables also see layer 1.** Pickups, switches, climbables and swim zones look for the
  `player` layer and layer 1 (`MDSGameplaySetup.player_detect_mask()`), so a player body of your own
  left on layer 1, as MDS's gates expect, can use them too. They only react to the `player` group.
- **The body is a 28 x 60 rectangle with its origin in the middle**, as `MDSBench.spawn_offset`
  (-32) and `MDSWorldGame._player_extent()` assume. A rectangle keeps ledge and wall checks exact.
- **Input is polled each physics frame** (`Input.is_action_pressed`, and an `MDSInputBuffer` noting
  presses), not taken from `_unhandled_input`: the bench and doors handle their own presses there,
  and nothing the player does consumes them.
- **Attacks run alongside movement.** `MDSAttackController` times attacks by frame data while the
  player keeps running and jumping (Hollow Knight's model); the `Attack` state is only used for
  the charged attack, which roots the player.
- **Slide is down + dash on the ground; ground pound is down + dash in the air.** The spec doesn't
  say which inputs; down + attack in the air is already the pogo attack, and `special` is spells.
- **Glide is jump held while falling.** A fresh jump press in the air is tried first (the double
  jump has a higher priority than the glide), so holding jump after an air jump glides.
- **Two more abilities ship as data:** `charge_attack` and `parry`, which the attack controller
  uses (Section 8 mentions both), beside the twelve movement and combat abilities.
- **Hit-stop ends by token.** Each hit-stop restores the time scale only if it is still the latest
  one asked for; comparing end times missed by a millisecond and left the game in slow motion.
- **Hold-to-toggle is for glide only.** The options' "Glide: press to toggle" sets
  `MDSPlayerGlideState.toggled`: a jump press while falling starts the glide (a double jump, when
  there is one, comes first) and the next press ends it. The spec also names dash, but the kit's dash
  is a single press, never held, so a toggle for it would change nothing.

## Combat

- **Damage is `max(1, round(amount × resistance × multiplier) − defense)`.** The spec names the
  inputs, not the order; defense is subtracted last so a resistance of 0.5 still halves a big hit,
  and every hit does at least 1 unless the resistance is 0.
- **Lava respawns.** `MDSLava` and `MDSLavaFall` hurting the player through `mds_environment_hurt`
  count as a pit: the player loses health and goes back to its last safe ground (or the room's
  checkpoint), like spikes in Hollow Knight. Other effects (steam vents, rockfall) only hurt.
- **A checkpoint's respawn point is 32 px above it**, so the player isn't put in the floor.
- **The projectile's fall is `drop`**, not `gravity`: Area2D already has a `gravity` property.
- **Hit flash is a shader** (`shaders/hit_flash.gdshader`) set on the body's visual while it flashes,
  turned off by the `feel/hit_flash` setting or the options' flash slider.
- **Pogo off hazards.** A hazard has no hurtbox (nothing to hurt), so the player's attack hitbox
  also looks at the `enemy_hitbox` layer and a hazard's hitbox is monitorable: an active down attack
  in the air that touches a HAZARD hitbox bounces the player, without hit-stop or mana. One bounce
  per swing, whatever it hit.
- **Damage numbers** are shown by `MDSHealth` for each hit that does damage (`MDSDamageNumber`, in
  the body's parent), while `feel/damage_numbers` is on. Breakables and switches take hits without
  health, so they show none.
- **Hitboxes and hurtboxes join the groups `mds_hitbox` and `mds_hurtbox`** (`MDSHitbox.GROUP`,
  `MDSHurtbox.GROUP`), for the F1 overlay.

## Enemies and bosses

- **Enemies come back after a rest by default** (`respawn = ON_REST`, Hollow Knight). The ones
  defeated since the last rest are kept in `ext.gameplay.rest_defeated` by object id, so a save
  and load doesn't bring them back early; NEVER uses MDS's `mark_defeated`.
- **A spawner's enemies are not saved**: they come back whenever their room loads.
- **Health comes from the data's stats.** An enemy built in code gets its stats before its health
  enters the tree (a health made first would keep its default 5).
- **The boss fight resets when the player dies**: the room is left, so the boss and arena load
  fresh; `boss_ended(boss, false)` is sent first, so the HUD and music know.
- **Boss music is the arena's `music`, else the boss's, else the area's `boss_music`**, played by
  `MDSMusic.play_boss()` when the fight starts.
- **Boss states are inner classes** (Dormant, Idle, Swipe, Charge, Slam, Volley, Stagger, Dead);
  a phase change staggers the boss, and its attacks speed up by the phase's `speed`.
- **`MDSGameplay` doesn't listen to `MDSWorldGame.defeated`.** An `MDSEnemy` rolls its own drops
  and reports its defeat (`record_defeat()`, the Bestiary and XP) as it dies, and arenas reset by
  being loaded again, so the signal would only repeat that. Ability popups (`ability_gained`) and
  rest-defeated enemies (`room_loaded`) work as the spec says.

- **Animations are clips, not baked SpriteFrames.** `MDSCharacterAnimations` builds its frames from
  its sheets and clips when they change, so cutting a sheet again never leaves stale frames.
- **Moves hold their last frame.** An animation that plays once stays on its last frame until its
  move or attack ends, rather than standing idle in the middle of a dash.
- **Moves that wait or vanish play only their own animation.** A wait run beside a dash would
  otherwise hide the dash.

## Items, economy and death

- **Equipment adds to `max_mana` too**, like `max_health` (`player_max_mana()`); mana is clamped
  when a charm comes off.
- **A shop's stock is kept per shop id and item id** (`ext.gameplay.shops[shop][item]`). A shop's
  id is its `shop_id`, else its object id. A bought UPGRADE item with an effect (a mask shard)
  applies it at once; other items go to the inventory.
- **Talking to a shop greets, then opens the shop screen** (the node in group
  `mds_shop_screen`); with none in the game it does nothing more.
- **An NPC with no dialogue box in the game still sets its lines' flags**, so story flags don't
  depend on the UI.
- **The corpse lies where the player died, or at its last safe ground when it died in the air**
  (falling into a pit), so it can always be reached.
- **With `death_reverts_to_save`, the penalty applies after the load**, to the saved currency;
  otherwise the corpse would hold currency the save gives back as well.
- **The death overview is off by default** (`MDSGameplay.death_overview_time = 0`): the spec
  makes it optional; with a time and an `MDSLevelOverview` child of the game, it pulls back for
  that long (skippable) instead of `death_delay`.

## Dialogue

- **How text comes in is a resource (`MDSTextReveal`), not an enum on the box.** A style answers one
  question, how many characters show after a time (`visible_characters(text, elapsed)`), so a
  style of one's own is a few lines, and a line, a conversation or a box can each have one. The
  line's wins, then the conversation's, then the box's. With none set the box types letters at
  `chars_per_second`, as it did before, so existing boxes look the same.
- **Word by word never shows part of a word.** A word comes in with the spaces after it; the
  beat after punctuation goes by the word's last character. Letter by letter has no beat after
  the line's last character, so a line is done as soon as its last letter shows.
- **The Text speed option scales time, not the style.** Slow, Normal and Fast multiply the time
  a style is given (0.6, 1, 1.8); Instant shows whole lines. A box can ignore it
  (`use_text_speed_option`), for a scripted scene timed to its text.
- **The player's lines are a flag on the line (`from_player`)**, not a speaker entry: the player
  has one name and portrait per box (`player_name`, `player_portrait`), shown on the right, so a
  conversation is written once whatever the player is called.
- **The one talked to is named by `get_dialogue_name()`** on whoever started the conversation (an
  NPC's or shop's `npc_name`, a boss's `boss_name`, a trigger's), else the line's `speaker`.
  Bosses, triggers and NPCs don't need a speaker typed on every line.
- **`MDSDialogueTrigger` is its own node (an `Area2D`) put on the object**, not a script the object
  must have: a door, a chest or a statue keeps its own script, and the trigger takes its parent's
  name. With `once` it is kept like a collected item (`store_object()`), so it stays quiet after
  a save and load.
- **A boss's defeat lines start as it starts dying**; the box pauses the game, so it fades away
  after them.

## Sound effects

- **Every sound is an event asked for by name, and every default event starts silent.** The kit
  ships no audio files: a game gets the whole set of moments wired up at once, and adding a stream
  to an event is all it takes to hear one. A game with no `MDSSfx`, or with a silent bank, sounds
  exactly as before.
- **`MDSSfx` hears the kit's nodes from outside** (the tree's `node_added`), through their existing
  signals, instead of each state or node playing its own sound. The states and nodes stay as they
  were, a game's own player subclass or enemy gets the same sounds, and turning `auto_connect` off
  leaves only the sounds a game plays itself. A node is marked with the MDSSfx that heard it, so a
  node that leaves and comes back into the tree is never heard twice.
- **A double jump is told from a ground jump by the air jumps it used up**: the jump state takes
  one before it jumps, so `MDSSfx` keeps each player's `air_jumps_left` from the frame before and
  compares. `player_land` only plays on the floor (grabbing a ledge, a rope or a grapple point
  counts as landing to the player) and not for the first touch of the ground as the game starts.
- **Steps come from the run animation's frames when it has step sounds**, so they match the feet;
  otherwise a stride timer (distance run, `footstep_stride`) stands in, so a game without
  animations still has steps.
- **Menu sounds come from the screens' own focus and buttons**, not a helper each menu calls: a
  focus change between two controls of one screen is `ui_move` (the first focus as a screen opens
  is quiet), a button press is `ui_confirm`, and a screen closing is `ui_back`, unless a button
  closed it (one click, not two).
- **The plugin adds the Music, SFX and UI buses** a project lacks, each sending to Master at 0 dB,
  and saves the bus layout, so the Options menu gets a slider per bus with no setup and nothing
  sounds louder or softer. `MDSMusic` now plays on Music, and both fall back to Master when the
  bus is missing.

## Editor integration and Demo world

- **`MDSAnalysis` boss grants:** `MDSAnalysis` treats room `boss_names` from room meta as grants
  prefixed by `boss:` (`boss:<name>`), so progression analysis recognizes boss defeat as unlocking
  subsequent spheres (`boss:Warden` gating Grove_06).
- **Gameplay issue validators:** the Issues tab (`MDSValidator`, `MDSWorldValidator`) reports the
  spec's checks only: an ability pickup with no `MDSAbilityData`, an item or flag required (by a
  gate, a barrier or an objective) that nothing grants, a boss arena with no boss or no doors, and
  an `MDSBoss` whose `boss_name` differs from its room's `boss`. The scanner records what they need
  (`ability_pickups_without_data`, `invalid_boss_arenas`, `boss_nodes`).
- **Scene tree pause cleanup:** `MDSGameplayScreen` and `MDSAbilityPopup` clean up their pause state
  via `Engine.get_main_loop()` in `_exit_tree()`, ensuring tree pause never persists when rooms or
  game instances are freed dynamically.
- **Headless test camera cuts:** Scripted multi-room tests set `MDSRoomCamera.room_transition = CUT`
  and `transition_time = 0.0` so room load sequences execute without transition delay timers.
- **Room view enemies are the template scenes** (`enemies/templates/mds_<kind>.tscn`,
  `MDSRoomCanvas.enemy_template()`), standing on the floor where clicked (their origin is their
  middle); flyers hover 100 px above it.
- **F2 grants the abilities the world file names**: room grants and gate requirements
  (`MDSWorld.get_known_abilities()`) that are abilities, not items, flags, bosses or objects.
- **The title screen goes through the game's save API.** For each slot it points
  `save_file` at the slot's file, asks `has_save_game()` / `read_save_game()` /
  `delete_save_game()`, and puts the game's own file back; Continue and New game keep the slot's
  file, as the spec says.
- **Glyphs follow the options.** The ability popup shows gamepad buttons when the options' input
  glyphs say so (Auto: when a gamepad is connected); its `gamepad_glyphs` export forces them.
- **The demo is built with MDS's own tools.** `build_gameplay_demo.gd` blocks each room out with
  straight-edged freeform shapes (rock, one-way ledges) and the kit's objects, then runs Convert to
  freeform (`MDSFreeformConverter`) and Decorate freeform (`MDSFreeformDecorator`) on it with the
  Mossgrove pack (Grove_*: Mossy rock, the Mossgrove stamps, Jungle foliage mounds) or the Sunken
  Gardens pack (Gardens_*: Garden limestone, Garden ledges, the garden stamps, Sunken ruin
  structures), with fixed seeds, so running it again builds the same rooms. `KeepClear` rectangles
  (`mds_protected`) keep the converted rock out of the spaces the moves need.
- **The demo's obstacles are sized from the default `MDSMovementConfig`**: a jump of about 90 px, a
  double jump of about 180, a dash of 96 px that only starts on the ground. Grove_02's high ledge is
  120 px over a hanging ledge 140 px over the floor (double jumps). Grove_07 is a lava cavern 72 px
  high, too low to jump in, with stepping stones 80 px apart (dashes: the kit's dash is ground-only
  and flat, so the low ceiling is what makes it needed). Gardens_05's shaft is 128 px wide and
  starts 160 px over the floor (a double jump into it, then wall jumps). Grove_02 and Gardens_02
  are climbed by ledges that end under their ceiling holes, as the gates there are on the ceiling.
- **The demo's Warden is gentler than the kit's default boss**: 18 health (two phases, at 100% and
  50%), 1 damage by touch and swipe, 3 shots a volley and a 1.2 s rest between attacks (the
  defaults: 30, 2, 5 and 0.9 s), so it can be beaten with the default attacks. The demo's lava does
  1 damage (`MDSLava` does 10 by default, more than the player's 5 health).
- **The demo test plays the route with inputs.** It holds and releases actions with
  `Input.action_press()` and notes presses in the player's `MDSInputBuffer`, steering to positions
  and checking where each jump lands (closed loop, not frame-counted scripts), and fights the Warden
  by watching its state as a player watches it. The ability popups and the bench only listen to
  input events, so those presses are `InputEventAction`s. No debug keys, and no `load_room()`:
  every gate is walked, jumped or dropped through. Separate checks load the three gated rooms
  directly and show each obstacle can't be passed without its ability.
- **The played run goes four times faster than real time.** The route takes about 100 s of game time
  played by the test (the spec's "about 10 minutes" is a first-time player's pace). The test raises
  `Engine.physics_ticks_per_second` and `Engine.time_scale` together by 4, so every physics step is
  still 1/60 s and the game plays exactly as at normal speed; the test takes about 30 s headless.
  Timers that count real time (hit-stop, the gate cooldown, the popup's minimum time) are shorter in
  game time there, so runs differ slightly from machine to machine; the route has room for that.
- **A key used up by its door still opens the gate behind it.** With `enforce_requirements`, map
  gates check their own `requires`; once a barrier with `consume_items` had taken the red key, the
  gate behind it (which requires `item:red_key` for the Progress tab) refused the player for good.
  `MDSWorldGame._on_gate_entered()` now counts a requirement an open `MDSGateBarrier` in the room
  asked for as met.

## The game in the player's language

- **The kit's text uses Godot's main translation domain, with no context.** A game's own
  translations are in that domain, so one `TranslationServer.set_locale()` turns the kit's text
  and the game's together, and a game that already translates "Map" or "Continue" shares them.
  The editor panel keeps its own domain (`MDSL10n`), so the editor's language never changes the
  game's.
- **Whole texts are translated by Godot, texts with values by the kit.** A label or button set to
  "Inventory" is translated as it shows (auto-translation); "Bought %s" goes through
  `MDSGameText.tf()`, which translates the pattern before the value goes in, so a translator sees
  `Куплено: %s` and never "Bought Crypt Key". The dialogue box turns Godot's translation off on its
  lines and translates them itself, so the typewriter counts the letters that show.
- **In the editor the text stays as written.** `MDSGameText` gives the source text when
  `Engine.is_editor_hint()`, so a tool script or a preview never saves a translation into a scene.
- **Ids are not translated.** Names are translation keys (`get_display_name()` translates
  `display_name`; an item with none shows its id capitalised, untranslated), and ids, flags,
  conditions and saves stay in the language they were made in. Map pins the player wrote are kept
  as written.
- **The kit's catalogs load as the game starts, at runtime.** `MDSGameText.ensure_loaded()` adds
  `locale/game/*.po` on first use instead of asking games to list them in Project Settings, so an
  update of the kit brings its translations with it.
- **Right to left only with a translation.** The dialogue box turns right to left when the locale
  is written so and a catalog for it is loaded, so a game in English stays left to right on a
  player's Arabic system.
- **No font is shipped.** Godot's fonts fall back to the system's for letters they lack
  (`FontFile.allow_system_fallback`, on by default), which covers Devanagari, Tamil, Arabic and
  CJK on the systems that have those fonts; a bundled Noto set would add tens of MB to every game.
  The README says to set a covering font in the theme for the same look everywhere.
- **The language row shows only when there is a choice.** With the source language alone the
  Options don't show it. Auto leaves the locale alone until the player picks a language, so a game
  that sets its own locale at start keeps it.
- **The game-text export is a template, not a catalog per language.** It lists the kit's texts
  and the game's once each; translators make the `.po` files with their own tools, as for any
  Godot game.

## Items and completion

- **The index lives in the world file, written by the scan.** Counting completion by loading every
  room scene at game start would be slow and would run room scripts; the World panel's scan
  already opens each scene, so it writes each room's `collectibles` list as it goes, and the game
  reads only the world file. A game whose world was never scanned builds the index once
  (`ensure_collectibles_index`), slowly, and the editor's next scan writes it for good.
- **Ids are the room and node path** unless a node has `mds_object_id`, the same ids
  `store_object` already saves, so taken pickups match the index without a new save field.
- **Only what stays taken counts.** A pickup that isn't `persistent` respawns, so it can't be
  "found"; it is left out of the totals and the Issues tab lists it (as INFO, since a respawning
  health drop is often meant). Currency pickups never count.
- **Weights are a world setting, not code.** Games disagree on whether rooms or secrets count
  toward 100%; `completion` in the world settings holds the weights, with items and bosses at 1 and
  rooms and secrets at 0 by default, which matches the common "items and bosses" count.
- **No migration for old saves.** A save gains a small `summary` when written; an older one simply
  shows no percent on the title screen until it is saved again, so nothing needs rewriting.
- **Item marks are off on an existing map view.** Turning them on would change games already made;
  Create game scene turns them on for new ones. Secret walls never show before they are found.

## Platforms and movers

- **One base, `MDSPlatform`, an `AnimatableBody2D`.** Synced to physics, it carries a
  `CharacterBody2D` standing on it with no code in the player, so every moving kind
  (route, falling, elevator) rides the same way. Its collision shape is made at run time from
  `size` and never saved, so resizing in the Room view is the only edit needed.
- **A route is points, or a `Path2D` when curves are wanted.** Points are drawn and dragged in the
  Room view without another node; a `Path2D` stays possible for designers who want curves.
- **Starting on a flag is a condition.** `start` ON_CONDITION takes any MDS condition, so a switch's
  `flag:lever_1`, an ability or an item all work, with no separate flag mode.
- **Nothing about platforms is saved.** A crumbled or fallen platform comes back after
  `respawn_time`, or when the room loads again; it never blocks progress for good.
- **The room check asks the node.** A node with `room_check_floors()` gives the outlines it can be
  stood on (a moving platform samples its route every 32 px, an elevator its stops) and one with
  `room_check_launch()` gives a spring's height; floors stacked closer than the player's height
  are dropped, since no one fits between them. So new kinds join the check without changing it.
- **A spring's height comes from the movement config.** `launch_velocity(height)` is √(2·g·h), the
  same gravity the jump uses, so a spring of 320 lifts the player 320 px whatever the config.
- **Elevators stay inside one room.** A shaft across rooms keeps using vertical gates, which the
  world map and the room check already understand.

## Shortcut door

- **One node that makes the two it replaces.** `MDSShortcutDoor` builds an `MDSGateBarrier` and an
  `MDSSwitch` when the game runs, so saving, opening and the switch's prompt behave exactly as they
  do for the pair, and the door adds no save field: the switch's flag and the barrier's stored
  object keep it open.
- **One-way by placement, not by code.** The switch stands on one side and the barrier is in the
  way from the other, so no check of where the player came from is needed. The switch takes
  interact or step only: a switch struck by an attack could be hit through the barrier.
- **It names its own flag.** A designer placing several shortcuts would otherwise have to invent
  and keep track of flag names; the editor writes `shortcut_<scene>_<node>` the first time the door
  is in a saved scene, and the game falls back to the same from its object id.
- **The analysis reads it as a switch and a barrier.** It writes `mds_grants` and `mds_requires`
  for the same flag, the metadata the pair would write, so the Progress and Issues tabs see the
  way as open only once the switch's room is reached.

## Secret covers

- **The cover takes the foreground when the game runs, not in the editor.** Moving tiles and
  shapes into the cover in the editor would put them beyond the Room view's undo and out of reach
  of its tools. So "Make secret cover" only places a cover over the selection, and the cover moves
  the Foreground layer's tiles and the foreground items inside it under itself at run time, where
  it can fade them as one.
- **An area that only notices the player.** Its collision layer is empty, so it never blocks the
  player or enemies; walls that hide a secret stay `MDSBreakable` walls.
- **Opening is kept as a stored object.** `store_object` already saves taken pickups and broken
  walls and is what completion counts, so a found cover needs no new save field and counts as a
  secret with no change to the totals.
- **It stays open.** Covers that close again when the player leaves would hide what was already
  found; `revealed_alpha` keeps a faint cover for games that want one.

## Cutscenes

- **One step resource with a kind, not a class per step.** A cutscene is edited in the inspector
  as one list; a single `MDSCutsceneStep` whose inspector shows only its kind's fields keeps that
  list readable and lets the MCP tool take flat `{kind, ...}` steps. A new kind adds a field set,
  not a class.
- **Parallel by a flag on the step.** `wait` off starts the next step at once. That covers a
  camera move during a walk or a fade under a line of dialogue without a nested group step, and
  the cutscene still waits for everything before it ends.
- **The player is held by reason.** `lock_input(reason)` keeps a set of reasons, so a cutscene,
  a menu and a room change can each hold the player without undoing each other. While locked the
  player still falls and slows to a stop, and `walk_to` walks it along the floor, so a scripted
  walk uses the real body and lands where it would.
  A room change still holds the player through `MDSWorldGame.changing_room`, as before, rather
  than a lock reason: the game's player may be any body, and the world game shouldn't need it
  to be an `MDSPlayer`. `is_locked()` reads both.
- **A skip runs the rest at once.** Skipping applies every step left instantly (flags, positions,
  music, fade) instead of jumping to the end, so a cutscene that sets flags or moves actors leaves
  the room the same whether it was watched or skipped. A conversation skipped part way sets the
  flags of the lines not yet shown (choices aside, since nobody chose). The end always unlocks
  the player and releases the camera, so a cutscene with a missing unlock step can't strand them.
- **Preview goes through Play from here.** The play request gained an optional cutscene path, so
  Preview runs the real game in the real room, with its saves and camera, rather than an editor
  imitation that could differ.


## Quests

- **The kit keeps quests, as it keeps items and flags.** `MDSGameplay` holds where each quest
  stands (`quests`: id -> step and done) and saves it in `ext.gameplay`, so a quest moves with
  the same save, load and new-game rules as everything else the kit owns. The save version went
  to 2, with a migration that gives an older save an empty quest list.
- **Steps are conditions, checked like objectives.** A step's `done_when` is an MDS condition
  string, and the kit checks quests on every change that checks area objectives. So a step can
  wait for anything a gate or objective can (an item count, a boss, a flag, an ability, another
  quest) with no new trigger nodes, and steps whose conditions are already met complete in a row.
  A step with no condition is for game code (`complete_quest_step`).
- **`quest:<id>` is one more condition kind.** Doors, objectives, dialogue lines and other quests
  can wait for a quest to be done. The analysis treats a finished quest as a grant: a quest whose
  steps can all be done by a sphere gives `quest:<id>` in that sphere, so a door behind it is
  placed in the right sphere and the Issues tab can say when a step can never complete.
- **The editor finds quests by their files.** The analysis scans the project's `.tres` files for
  `MDSQuestData` (reading one line of each) rather than asking for a list, so a quest only made as
  a file is still checked. Quests that live inside another resource are not found; they are
  rare, and the game itself still runs them.
- **The quest log lives in the Journal tab.** Quests are listed above the lore entries rather
  than in a new tab, to keep the pause menu's tabs as they are for games that don't use quests.


## Status effects

- **Statuses live on `MDSHealth`.** Everything that can be hurt already has one, and the hit that
  carries a status already arrives there, so the player, enemies, bosses and breakables all take
  statuses with no new node. Owners read `get_speed_factor()` and `is_frozen()` and listen to
  `statuses_changed`, rather than each status reaching into the player or the enemy.
- **Ticks are not hits.** A tick is an `MDSDamageInfo` with `status_tick` set: it goes through
  resistance, defense and the death rules like any damage, but gives no invulnerability, no
  flash, no hurt state, no knockback and no hurt sound. Otherwise poison would make the player
  untouchable or stun-lock it every second.
- **Resistance is the one dial.** The status's `damage_type` picks the resistance that scales it:
  ticks are multiplied by it, and slow and freeze are weakened by it (never strengthened past
  their own values, so a weakness can't freeze something for ever). A resistance of 0 is immunity,
  which needs no extra flag.
- **The player is slowed through its config, frozen through its input lock.** A slow scales the
  running and air speeds `_refresh_config` already builds, so dash, knockback and moving
  platforms keep working; freeze uses the same lock that cutscenes and dialogue use (reason
  `frozen`). An enemy's slow scales the velocity of its own moves, and a freeze pauses its state
  machine, so each enemy type needs no changes.
- **They end at a bench.** Resting heals, so it clears statuses too. Statuses are not saved: a
  load starts with none, as it starts with full health.

## Enemy navigation

- **Built from the room's collision, when the game runs.** `MDSRoomNavigation` takes the solids
  the room check already copies (`MDSRoomCheck.solid_polygons`) and bakes them with
  `NavigationServer2D`. Nothing is baked in the editor or saved in the scene, so a room needs no
  extra step after its tiles change, and old rooms get navigation with no edits.
- **Only rooms with enemies get one.** `MDSWorldGame` adds it when a room loads with an
  `MDSEnemy` or an `MDSSpawner`; a room that has its own keeps it, so its numbers can be set.
- **Steering, not a new movement.** Enemies still move with their own states; `steer_toward`
  only changes the direction they aim, to the next corner of the path. With no navigation, or
  `use_navigation` off, it is the straight line they used before, so each state works either way.
- **Walkers follow the path sideways only.** A walker can't fly, so it faces the way the path
  goes and keeps its own ledge and wall checks. It steps off a ledge only when the player is
  below and the path does not climb, so it never walks off into a pit to chase someone above.

## Puzzles, rising ground and rewinding

- **A solved puzzle is a save, not a checkpoint.** `MDSPuzzle` calls `MDSWorldGame.save_game()` with
  itself as the save point, so dying and loading both use the way benches already work, and a bench
  rested on later simply takes over. It stands where the player comes back to; where the player
  happened to be when it was solved may be in the air or about to be buried.
- **An unsolved puzzle starts afresh.** The kit keeps flags after dying, which would leave a puzzle
  half done or hopeless. Its own `reset_flags` are cleared as its room is entered; nothing else is.
- **One flag for a level, not one for each.** Rising ground reads a number from a flag, which the
  save, quests and requirements already know, so requirements only had to learn `=` and `>=`.
- **Rising ground moves bodies itself.** Its shape grows, and a growing static shape pushes nobody.
  It lifts them by what they are below its surface, after asking whether there is room: a floor
  that waits is a puzzle, one that crushes the player into the ceiling is a bug.
- **Rewinding is told, not recorded, for scenery.** What fell before the game began has no recording,
  so PLACED objects are given their past place. Only bodies that move by themselves are recorded.

## Holding things in time, pendulums and waves

- **Held is not frozen.** A freeze is a status: it can be resisted, its touch still hurts and it isn't ground.
  What is held is a thing to use, so it is always harmless and always solid, whatever it is.
- **Enemies need no node for it.** The player's power finds them by their group and gives one its
  `MDSAnchorable` as it takes it, so an enemy made before this can be held too.
- **An enemy held is no safe ground.** The player is never brought back to where one stood.
- **A pendulum is worked out, not simulated.** Its angle comes from a clock, so `angle_in()` can say where it will
  be, a row of them never drifts apart, and it goes on just where it was held.
- **The enemies of a wave stand in the scene.** They are placed and set as any others and only wait, out of the
  world, for their turn; an `MDSSpawner` makes copies of a scene instead.
- **A ring is one stretch of the map.** The area keeps its rooms where they are, and the player is put across
  from one edge to the other; nothing else (rooms, the map, the save) has to know that it is round.

## Planes, currents and sounds

- **A plane is a node, not a layer.** What is in another plane is taken out of the world with
  `process_mode` DISABLED, which also takes its bodies out of the physics. Collision layers would have
  asked every object, enemy and template to know about planes.
- **The player's plane is a story flag.** It is in the save, and everything that takes conditions can ask
  for it, with nothing new to learn.
- **Some things run on while their plane is away.** A timed switch counts its time through a small child of
  its own, or a door opened from behind would never shut. An enemy that follows counts from the kit.
- **A boss that crosses planes is under none.** `own_plane` says where it is, so its fight never stops: what
  it does goes past a player who has stepped out of its plane.
- **A current brings a speed about, it doesn't push.** The player nears `flow` at `strength`, so a current
  is as strong at any frame rate and with any gravity, and stopping at its top needs no springs.
- **A flag that was never set equals nothing.** `flag:x=0` is not met until something sets it, so a
  condition can't be met by a name typed wrong. `at_start` is how a switch says what is so from the start.
- **The kit's sounds are found, not wired.** `MDSSfx` listens to what enters the tree and maps signals to
  events by kind. An `MDSSoundEmitter` on an object silences only the signals it names.

## The health bar

- **Points stay, health is finer.** Everything is authored in points, as it was for marks; `health_unit` only says
  what one is worth to the player. So turning marks into a bar changes no fight, and no scene has to be edited.
- **Marks stay the default**, and `health_unit` 1: no game changes until its developer says so.
- **A save carries its unit**, so the unit can be changed in a game that people already play.

## Menu themes

- **A theme is the developer's, not the player's.** It is a world setting and never one of the player's
  options, so what a game looks like is decided once, by who makes it.
- **No theme is the old menu, untouched.** The themed map and inventory are drawn by classes of their own; without
  a theme none of them is made, and existing games look as they did.
- **Drawn in code, not from pictures.** Frames, surfaces, rooms and item pictures are shapes and shaders, so a
  designer can change any color or size, and they stay sharp at every resolution.
- **The templates are only read.** A theme of one's own is a copy in the project, so updating the add-on never
  changes it.
- **A theme is for the whole game** (`whole_game`), as a game with two looks has none. What stands over the
  world itself (the names of areas, the money) is written light on dark even by a theme that writes dark on
  light, for there is no telling what is behind it.
- **The 2.5D themes come with MDS 2.5D**, and the kit finds them by folder: neither add-on needs the other.
