# What the MCP tools cover

Each feature of the plugin and the tool that does it. `tests/test_mcp_protocol.gd` checks that every tool is named here and that every tool named here exists.

Two kinds of tools do the work:

- **Specific tools** do what the panel's dialogs and buttons do.
- **Generic tools** build anything that is set up through exports. They read a class's exports when called, so a new export, a new class, or your own class extending one of the plugin's needs nothing added to the server. `mds_class_list` says what can be made, and `mds_class_info` what each holds.

## Generic: every class of the plugin

| What | Tools |
|---|---|
| What there is | `mds_class_list`, `mds_class_info`, `mds_catalog` |
| Resources in files: items, abilities, equipment, enemy data, attacks, dialogue, shops, movement, moves, styles, backdrops | `mds_resource_create`, `mds_resource_copy`, `mds_resource_get`, `mds_resource_update`, `mds_resource_find` |
| Scenes, and nodes in any scene: pickups, doors, NPCs, weather, backgrounds, cameras, 2.5D depth, the game's own nodes | `mds_scene_create`, `mds_scene_tree`, `mds_node_get`, `mds_node_add`, `mds_node_update`, `mds_node_remove` |

Scenes can inherit from others (`mds_scene_create` with `inherits`), which is how a project makes its own enemy from a template.

## Map: Map view and Full view

| In the panel | Tool |
|---|---|
| New world, Open world, World settings | `mds_world_create`, `mds_world_list`, `mds_world_get`, `mds_world_update`, `mds_editor_open` |
| Menu themes: the look of the game's menus, health bar, dialogue and other screens | `mds_resource_find` (class `MDSMenuTheme`) lists them, `mds_world_update` (`menu_theme`) picks one, `mds_resource_copy` and `mds_resource_update` make one of your own |
| New room here, Draw room, Delete room | `mds_room_add`, `mds_room_remove` |
| Paint and Erase cells | `mds_room_cells` |
| Duplicate room | `mds_room_duplicate` |
| Move rooms or an area, Extend room | `mds_rooms_move`, `mds_rooms_extend` |
| Inspect tab: type, status, boss, grants, notes, parallax, backdrop, background, weather, darkness | `mds_room_update` |
| Areas tab: all of an area's values, Rename, Delete | `mds_area_set`, `mds_area_remove` |
| Merge rooms, with its cave and walls options | `mds_room_merge` |
| Create scene | `mds_room_scene_create` |
| Add scenes to map, Assign scene | `mds_room_from_scene` |
| Fit room to scene, and bringing gates over either way | `mds_room_sync` |
| Add, move and connect gates, Auto-connect facing gates | `mds_gate_add`, `mds_gate_update`, `mds_gate_remove`, `mds_gate_connect`, `mds_gate_disconnect`, `mds_gates_auto` |
| Doors between touching rooms, joining parts apart | `mds_area_link` |
| Link rooms, links' values | `mds_link` |
| Pins | `mds_pin` |
| Add layer, layer names | `mds_layer` |
| Generate area | `mds_area_generate` |
| Generate caves for an area | `mds_area_generate_caves` |
| Full view's outlines, Generate map | `mds_sketch`, `mds_sketches_generate` |
| Import map image | `mds_map_import` |
| Import from MetSys map | `mds_world_from_metsys` |
| Map styles | `mds_catalog` with `map_styles`, the `map_style` setting of `mds_world_update`, `mds_map_style_template` |
| Create game scene, Gameplay Kit setup | `mds_game_scene_create`, `mds_gameplay_setup` |
| Map pickups, map stations | `mds_room_place` (kind gameplay, `map_pickup`, `map_station`) |
| Platforms, elevators, springs, conveyors | `mds_room_place` (kind gameplay, `moving_platform`, `crumbling_platform`, `timed_platform`, `falling_platform`, `elevator`, `spring`, `conveyor`) |
| Shortcut doors | `mds_room_place` (kind gameplay, `shortcut_door`) |
| Secret covers | `mds_room_place` (kind gameplay, `secret_cover`) |
| Cutscenes | `mds_cutscene_create`; `mds_room_place` (kind gameplay, `cutscene_trigger`) |
| Quests | `mds_resource_create` (class `MDSQuestData`, steps as `{class: MDSQuestStep, set}`); a dialogue line's `start_quest` |
| Status effects | `mds_resource_create` (class `MDSStatusEffect`, or `MDSCureEffect` for an item); an attack's or hazard's `status` with `mds_resource_update` or `mds_node_update` |
| Sound bank and sound effects | `mds_catalog` (sound_events), `mds_gameplay_setup` (sound_bank), `mds_sound_event_set` |

## Rooms: Room view

| In the panel | Tool |
|---|---|
| Paint and Erase tools, Palette, starter tileset | `mds_room_paint`, `mds_tileset_create` |
| Shape brushes: rectangles, uneven shapes, curved faces (convex, concave, slope, rounded, quarter-pipe, S-curve, hill, mesa, wave, steps, spikes), mirror, rough | `mds_room_paint_shape` |
| Generate room | `mds_room_generate` |
| Cave shape Skeleton: its profile, tries and variance (arguments of Generate room and Generate caves), measuring rooms' caves, writing a profile from them | `mds_room_generate`, `mds_area_generate_caves`, `mds_cave_stats`, `mds_cave_profile` |
| Decorate | `mds_room_decorate` |
| Freeform tool and its ready-made structures | `mds_room_freeform_add`, then `mds_node_update` for its points, style and role |
| Repair twisted shapes | `mds_room_freeform_repair` |
| Convert to freeform | `mds_room_convert` |
| Fill what is outside the room's shape | `mds_room_fill_outside` |
| Decorate freeform | `mds_room_decorate_freeform` |
| Trace drawing, with its colors, styles and outputs | `mds_room_trace` |
| Place tool: tiles off the grid | `mds_room_tile_piece` |
| Stamps, effects, enemies, scenes, Gameplay Objects list | `mds_room_place`, `mds_enemy_configure` |
| Stamps tool's Along a path (with Turn, By slope, Hang) and Collision | `mds_room_stamp_path`; `collision` on `mds_room_place` |
| Stamps tool's Refresh placed | `mds_room_stamps_refresh` |
| Import parallax folder (numbered pictures to a background scene), the Parallax tester's changes to many layers at once | `mds_parallax_import`, `mds_parallax_edit` |
| Items in the room, Delete | `mds_room_items`, `mds_room_remove_item` |
| Objects stood on the floor | `mds_room_fit_objects` |
| Clear hidden tiles, broken cells | `mds_room_tidy` |
| Add a spritesheet, collision, tile kinds, terrains from a block of tiles | `mds_tileset_get`, `mds_tileset_edit` |
| Seeing a room | `mds_room_ascii`, `mds_room_preview` |

## Fights: Fight editor

| In the panel | Tool |
|---|---|
| The graph, each move's fields, the checks | `mds_fight_get` |
| Add (any move, a library move by id, a random one of several), move, reorder, copy, remove (with what it holds, or keeping it), switch moves off and all back on, move looks (set, share), conditions, phases, recipes, combat styles, Make editable | `mds_fight_edit` |
| The running fight on the graph | `mds_fight_live` |

## Checks and exports

| In the panel | Tool |
|---|---|
| Issues tab | `mds_validate` |
| Progress and Stats tabs (completion counts), routes | `mds_analysis` |
| Check room geometry | `mds_room_check` |
| Rescan, Scan project folder | `mds_scene_scan` |
| Export: JSON, dot, Markdown, PNG, game text (.pot) | `mds_export`, and `mds_map_preview` for a quick look |
| Play from here, Run this room scene only, Stop | `mds_play`, `mds_stop` |

## MetSys mode

The map file is MetSys', painted in its editor, and no tool writes it. What changes is the notes beside it, as in the panel.

| In the panel | Tool |
|---|---|
| Rooms, doors, start room | `mds_metsys_get` |
| Room notes, door requirements, one-way doors, start room, player for the checks | `mds_metsys_annotate` |
| Links and pins | `mds_link` and `mds_pin` with `map` |
| Issues, Progress, room checks | `mds_metsys_check` |
| Export | `mds_metsys_export` |
| Play from here | `mds_play` with `map` |

## Rendering: MDS-SRP

| What | Tool |
|---|---|
| Ready-made Looks and Look overrides, the project's Look files | `mds_catalog` with `render_looks` |
| A Look's own values (ambient light, fog color, wind) and its passes' (bloom, atmosphere, water...) | `mds_srp_set_look_param`; a new Look with `mds_resource_copy` from a ready-made one |
| Lights, Look volumes | `mds_srp_add_volume`; lights (`MDSLight`), light shapes, water surfaces, dust, god-ray sources with `mds_node_add` |
| Depth bands and actors (the Rendering menu's Selection items) | `mds_srp_assign_bands` |
| Per-object glow (Selection: glow), its profile (a preset or a file, tuned on the spot) and mask, glow masks beside the sheets (Selection: make glow masks), normal maps (Selection: normal map) | `mds_srp_object`; profile files with `mds_resource_create` class `MDSGlowProfile` |
| Groups that glow or get normal maps while a Look runs (`glow_by_group`, `normal_groups`) | `mds_srp_look_groups` |
| Quality: the world's Render quality, a scene pipeline's quality and Auto target fps | `mds_srp_quality`; a Look's own with `mds_srp_set_look_param` |
| The graphics card, the quality Auto starts at for each kind of card, the lights each quality draws | `mds_srp_gpu` |
| A running game's debug views, pass timings, quality in use and graphics card | `mds_srp_debug_view`, `mds_srp_stats`, `mds_srp_gpu` |

## The server itself

| What | Tool |
|---|---|
| State of the server | `mds_status` |
| Many edits as one step | `mds_batch` |
| Undo and what can be undone | `mds_undo`, `mds_history` |
| Saving scenes open in the editor | `mds_editor_save_scenes` |

## What needs the editor

These answer with an error when the server runs on its own, with the editor closed:

- `mds_play`, `mds_stop`: running a game is the editor's.
- `mds_fight_live`: the running game reports to the editor.
- `mds_srp_debug_view`, `mds_srp_stats`: the running game's pipeline talks to the editor.
- `mds_editor_open`, `mds_editor_save_scenes`.

`mds_export` with `png` draws the map as the panel does only in the editor with a window, since Godot has no drawing headless. Otherwise it draws a plain map from the rooms, areas and gates, and says so in its result. Both have the sidecar, so `mds_map_import` reads either back exactly.

`mds_room_preview` draws the room's tile layers, freeform shapes, gates and enemies itself, so it isn't the game's rendering. Stamps, effects and pictures aren't in it: `mds_room_items` lists them.

## MDS 2.5D (the add-on in `addons/MDS25D/`)

The add-on adds these while it is enabled. Each has a node or resource behind it, so the generic node tools reach them too; these do it in one call and check what they are given.

| What | Tool |
|---|---|
| The world's 2.5D view: on, perspective or orthographic, tilt, angle, pixels in a metre | `mds25d_settings` |
| The view in the game scene: hiding the 2D ground and backgrounds, which bodies get a model by themselves, 3D scenes for enemies, bosses and objects, 3D effects, draw distance, water and waterfalls in 3D, rooms' animations and their speed, the animated 3D backgrounds, readying the next rooms and how long a room change takes | `mds25d_view` |
| The sun, 3D lights from MDS's 2D lights, the world's Environment | `mds25d_light` |
| Toon bands and outline for all the 3D | `mds25d_art_style` |
| How rooms are built in 3D from their collision: depth, back wall, colors, textures, chunks | `mds25d_room_style` |
| Dressing those rooms with a stone kit: sandstone edges around cave rock, deep platforms on pillars, ledges, an arcade, ruins and haze; presets, your own pieces, and the rules (steps) that build it all | `mds25d_room_kit` |
| A room's own 3D scene in place of the built one | `mds25d_room_scene` |
| A room's 2D collision made from its own 3D scene | `mds25d_room_collision` |
| An area that closes on itself round a hollow, the 3D scene behind all its rooms, and the light of an area or a room | `mds25d_area` |
| How the animations in a room's own 3D scene play: which play as the room loads, loop, how fast, a story flag that plays one, each clip's sound, and each moving object of a clip on its own (parts: speed, reverse, offset, flag, sound) | `mds25d_room_animations` |
| The animated 3D background behind a room, an area or the world: auto (from the room's 2D background) or a preset | `mds25d_background` |
| A hazard in a room (spikes, thorns, pit, saw, laser, fire jet, crusher, electric fence): on always, timed, by a story flag or by game code, travelling, with sound | `mds25d_add_hazard` |
| A 3D model for the player, an enemy or a boss: its animations for each state and attack, size, depth, the built-in figure's colors and glow, things held or worn | `mds25d_model` |
| A gameplay object's 3D look: a built-in shape or a 3D scene | `mds25d_object` |
| 3D props in front of and behind the play plane, and turning machines (gear, cog, water wheel) | `mds25d_add_prop` |
| A room's play plane bending into the screen | `mds25d_add_path` |
| Checking a 3D model before it is used | `mds25d_check_model` |
| Timing an attack's frames to a model's animation | `mds25d_match_attack` |
| Reading all of it for a world, its game scene and a room | `mds25d_get` |

## What has no tool

These only change how the panel looks, or are other ways of doing what a tool does directly:

- Zoom, pan, dock and floating window, tabs, keyboard shortcuts, snapping, Show filters and color modes, the 2.5D preview toggle, showing weather and backgrounds in the Room view.
- Selecting, dragging, resize handles, copy and paste on the canvas: `mds_node_update` and the paint tools take exact values.
- Copy room id, cell coordinates or scene UID: `mds_world_get` and `mds_metsys_get` return them.
- Painting in a MetSys map: MetSys' own editor does that.
- Which world the panel shows when it opens: the editor keeps that per user.

## Exceptions to "no tool runs code"

`mds_play` runs the project's game, so it is `full` tier and works only in the editor. No other tool starts the game. Loading a scene still runs its `@tool` scripts, as opening it in the editor does.
