# Procedural dungeon generator: implementation plan

Status: Phases 1 to 6 (mission and locks, layout, commit with ownership and the MCP tool, biomes and interiors, population, the panel dialog and the demo) are built. The World tab's area graph (Phase 6) is not. Written against `main` at 7e8b517 (Release 3.6.0).

## 0. What it is for

The target is games built like Silksong: a hand-built world of connected rooms, split into biomes and gated by abilities, with organic cave-like rooms. Those games aren't procedurally generated, and a generator can't make one. What it can make is a **playable first draft** of one: the world's map, its progression, and rough rooms that a designer then rebuilds by hand.

That shapes every decision below:

- **World scale first.** The gating in these games spans the whole world, so the generator plans a world of areas (biomes). A single dungeon is the small case of the same thing.
- **Organic first.** Room interiors default to cave styles chosen by biome. Boxy chambers are one theme among several.
- **Hand edits are protected.** A room someone has changed is never overwritten by a reroll.
- **Backtracking is measured.** Every new ability has to open earlier rooms, and the report shows how many.

The generator only uses original structure. It doesn't copy any game's map, names or layouts (see Non-goals).

## 1. Is the cave/terrain generator a dungeon generator?

No. MDS has two kinds of generator today, and neither one decides what a dungeon is *for*.

| Generator | Level | What it decides | What it leaves out |
|---|---|---|---|
| `MDSAreaGenerator` (`core/area_generator.gd`, Generate area, `mds_area_generate`) | World map | An area's outline (rectangle, irregular, freeform, hybrid). It splits the outline's paint cells into rooms (rects, L/T/U, shafts) and joins neighbours with a random spanning tree plus `loops` extra doors (`doors()`). | It has no start room or goal. Every room is the same kind, with no type, boss, save, shop or treasure. Doors have no `requires`, so nothing is locked and there are no keys or abilities. There are no one-way doors, no critical path and no difficulty curve. |
| `MDSRoomSketches` (`core/room_sketches.gd`) | World map | Outlines that the user draws are split into rooms the same way as above. | The same gaps as above. |
| Generate cave (`MDSRoomPainter.generate_cave`, `mds_room_generate`, `mds_area_generate_caves`) with its styles: `MDSCaveSkeleton` (trunk and branches), `MDSCaveShapes` (letter shapes), `MDSRectRooms` (`"rooms"`: BSP chambers), `MDSOpenLayouts` (outdoor, arena), plus `MDSRoomHazards` | Inside one room | The terrain tiles of one room: where the rock and the air are, ledges, hazards, and whether every gate and chamber can be reached by walking, jumping or falling (`climb_reach`). | It works on one room at a time and doesn't know the room's role in the area or what the room should hold. |

`MDSRectRooms` is the closest thing to a dungeon. It runs BSP chambers with corridors inside **one** room, but it still has no locks, keys, roles or progression.

The data model and runtime can already describe a dungeon. Nothing generates one yet:

- Rooms have a `type` (`MDSAnnotations.ROOM_TYPES`: hub, save, boss, mini_boss, shop, treasure, secret, challenge, corridor and others), plus `boss` and `grants`.
- Gates have `requires` (abilities, `item:<key>`, `object:<id>`, `boss:<name>`) and `one_way`.
- `MDSGateBarrier` enforces `requires` at runtime. `MDSAbilityPickup`, `MDSPickup`, `MDSCheckpoint`, `MDSArenaDoor`, `MDSSwitch` and `MDSBreakable` supply the keys, saves and arenas.
- `MDSAnalysis` already computes progression spheres, save distance, chokepoints and dead ends. `MDSWorldValidator` reports issues.

So the dungeon generator does **not** need a new runtime. It needs a new design stage in front of the existing geometry: **mission first, then space, then terrain, then contents, then verification**.

## 2. Goals and non-goals

### Goals

- **A world, not only a dungeon.** The generator plans a world of several areas (biomes) with abilities that gate across them, then plans each area's rooms. One area on its own is the same pipeline with a world of one.
- **Mission before geometry.** The generator decides the dungeon's structure first: start, goal, a critical path, lock-and-key cycles, ability gates, optional branches, secrets, saves and shops. Only then does it lay the structure out on the map.
- **Metroidvania-aware.** Gates can be locked by keys (consumed `item:` keys), abilities (non-consumable, so they enable backtracking) or bosses. One-way drops and shortcuts that open later are supported.
- **Provably completable.** Every generated dungeon is checked with `MDSAnalysis`. All rooms must be reachable, every key must be reachable before its lock, and no one-way door may lead to a softlock. A dungeon that fails is regenerated from the next derived seed. A broken dungeon is never written to the world.
- **Deterministic.** The same seed, parameters and `VERSION` give the same dungeon. Each stage gets its own salted RNG, as `MDSAreaGenerator._reseed` already does.
- **Reuses what exists.** Room interiors come from Generate cave (style chosen by role). Doors come from `MDSAreaTools.add_door` and `connect_gates`. Objects come from the `mds_room_place` templates. Checks come from `MDSAnalysis` and `MDSWorldValidator`.
- **A draft that hands over to people.** Generated rooms are marked `status: "blockout"`. Once a designer edits a room, the generator treats it as theirs and leaves it alone (§3.9).
- **Usable from every entry point:** the panel dialog, the MCP tool, and GDScript (plain data, no editor needed, like `MDSAreaGenerator`). The whole result is one undo step.

### Non-goals (for v1)

- **A finished game.** The output is a draft. Jump spacing, enemy placement, scenery, secrets in the art and boss fights stay hand work.
- **Roguelike runtime generation, meaning a new world on every play.** v1 runs at edit time. Section 9 covers running it at runtime later.
- **Copying a specific game.** The generator has no templates of a real game's map, areas, names or layouts, and none will be added.

## 3. Pipeline

```
params + seed
  │
  ├─ 0. World plan         MDSWorldMission     areas (biomes), their links, where each ability is found
  │                                            then, for each area:
  ├─ 1. Mission graph      MDSDungeonMission   abstract rooms and edges: roles, locks, keys
  ├─ 2. Progression        MDSDungeonLocks     key/ability placement, sphere ordering
  ├─ 3. Spatial layout     MDSDungeonLayout    embed the graph on the paint grid
  ├─ 4. Verify (abstract)  MDSAnalysis on a scratch MDSGraph      ── fail → retry 1–3
  ├─ 5. Commit to world    rooms, areas, gates, requires, types (one checkpoint)
  ├─ 6. Room interiors     generate_cave per room, style by role
  ├─ 6b. Art and dressing  MDSDungeonDressing  tiles, parallax, stamps, scenery, effects by biome
  ├─ 7. Population         pickups, barriers, saves, bosses, enemies, treasure
  └─ 8. Verify (concrete)  MDSWorldValidator + climb_reach per room ── fail → repair or report
```

Steps 0 to 4 are pure data and fast, so they can retry many times. Step 5 is the first step that touches the world. Steps 6 to 8 are slow and run once, with repairs on the spot rather than a full restart.

### 3.0 World plan: `core/world_mission.gd` (`MDSWorldMission`)

This stage plans the world before any area. Its nodes are areas and its edges are the links between them. It uses the same cyclic patterns and assumed fill as §3.1 and §3.2, one level up:

- **Areas.** Each area gets a biome (§3.6), a rough size in rooms, and a place in the world's sphere order. The first area is reachable from the start. Later areas sit behind abilities found in earlier ones.
- **Abilities across areas.** Each ability is found in one area and locks links in others. An area can be entered early through one side and finished later, once an ability from elsewhere opens its other side. That is what makes backtracking pay off.
- **Links.** Each link between two areas becomes a door between a room on each side when the areas are laid out. A link can be one-way, or shown as an elevator or another transition (`links` in the world).
- **Map placement.** Areas are placed as boxes on the world map, joined where they link, avoiding existing areas. Each box is then the box that §3.3 lays that area's rooms out in.
- **Per-area mission.** For each area, the world plan passes its entrances and exits, the abilities the player has on arrival, and the abilities found there to §3.1. The area's own mission is then built around them.

The parameters are:

- `areas` (the number of areas, or a list of `{name, biome, size}`)
- `abilities` (in the order you'd like them found, or let the generator pick)
- `start_area`
- `world_loops` (0 to 1, links that make loops between areas)
- `one_way_links`

`MDSWorldMission` with one area and no links is exactly the single-dungeon case.

### 3.1 Mission graph: `core/dungeon_mission.gd` (`MDSDungeonMission`)

This stage builds an abstract graph. Each node has a `role`: entrance, normal, corridor, hub, save, shop, treasure, secret, challenge, mini_boss, boss, goal, or key holder. Each edge has a `lock`: none, a key, an ability, a boss, one-way or a shortcut.

The graph is built by **cyclic generation**: a main loop between the entrance and the goal, with sub-cycles inserted into its edges. This gives loops and backtracking instead of a plain tree, which is what a Metroidvania needs. Each cycle type is a small template (a "pattern") with an id:

| Pattern | Shape | Use |
|---|---|---|
| `lock_key` | Two paths around a loop. The key lies on the long path and the lock on the short one. | The classic key-and-door loop. |
| `ability_gate` | A branch that is blocked until a later ability is found, then pays out on the way back. | Metroidvania backtracking. |
| `shortcut` | A long path, with a one-way door back to the start that opens from the far side. | Quick return after a hard stretch. |
| `gauntlet` | A linear chain of challenge or corridor rooms ending in a reward. | Pacing. |
| `hidden` | A secret room behind a breakable wall (`MDSBreakable`). | Secrets. |
| `hub` | A star of rooms around one room. | Orientation. |

The parameters are:

- `size` (number of rooms, or a min and max)
- `branching` (0 to 1)
- `loops` (0 to 1)
- `keys` (the number of key locks)
- `abilities`: the ability ids this dungeon grants. Each can be used as a lock after it is found. The list can be empty.
- `required_abilities`: abilities the player already has, which can lock edges from the start.
- `boss`: a name, or none
- `saves_every` (the save distance target, from `settings.save_distance_warn`)
- `secrets`, `shops`, `treasure`
- `patterns`: weights for the patterns above

The output is plain dictionaries, so it serializes and previews easily. It also has a `to_graph()` that returns an `MDSGraph`, which steps 2 and 4 use with `MDSAnalysis`.

### 3.2 Progression: `core/dungeon_locks.gd` (`MDSDungeonLocks`)

This stage places keys and abilities so the dungeon can always be completed.

*As built in Phase 1:* the mission is built in regions, one per lock, so the order of the locks is known before any item is placed. That makes a **fill in order** enough, which is simpler than assumed fill and gives the same guarantee:

1. Locks are taken in the order they open regions.
2. Each lock's key or ability goes in a new treasure room off a room the player can reach with the locks before it, in the region the previous lock opened, far from the entrance.
3. So every lock is found before its door, and each lock adds a sphere of its own.

`MDSDungeonLocks.verify` then checks the result with `MDSAnalysis`, plus what the analysis can't see:
- **Softlocks:** from every room, with what the player holds on first reaching it, the goal must still be reachable.
- **Bypasses:** no region can be reached without its own lock, whatever else the player holds.
- **Keys:** each key opens exactly one door.
- **Saves:** no room is further than `saves_every` from a save.

Shortcuts and world loops only lead back into the region the current one was entered from (`region_from`), so they can't skip a lock.

The rules are:

- An `item:` key is consumed, so it cannot be used twice. Each key gets exactly one lock and must be reachable before that lock.
- An ability lock means every edge locked by that ability stays closed until the room that grants it.
- A one-way edge must never strand the player. Its exit has to reach back to its source, or reach the goal, with the items available at that point.
- The boss edge always guards the goal.

The output is the `requires` and `one_way` of every edge, the `grants` of every node, and the sphere of each node. The sphere is the "depth" used later for difficulty.

### 3.3 Spatial layout: `core/dungeon_layout.gd` (`MDSDungeonLayout`)

This stage embeds the mission graph on the paint grid inside a box, or inside a drawn outline. It runs in this order:

1. **Size by role.** Each role has a room size range in paint cells:
   - boss: a large arena
   - corridor: 1 cell high, long
   - shaft: tall and narrow, used when an edge needs a vertical climb (a double jump or wall climb ability)
   - save, shop: small
   - hub: large
   - normal: within `room_min` to `room_max`, as in `MDSAreaGenerator`
2. **Place rooms** depth-first from the entrance, along the mission graph's spanning tree. Each room is put against its parent on a free side, so the two rooms touch and `MDSAreaTools.door_between` can make a door. Placement uses **backtracking with a budget**: a room that cannot fit undoes its sibling subtree and tries another side or size.
3. **Close the loops.** Each cycle edge that isn't in the tree needs its two rooms to touch. When they don't, the generator adds a corridor room between them, routed by A\* over free paint cells (the corridor role). When no corridor route exists within the budget, layout fails and the stage retries.
4. **Direction preferences.** Edges have a direction:
   - One-way drops go down.
   - Ability-gated vertical edges (double jump, wall climb) become shafts.
   - The goal and boss sit far from the entrance, measured in grid distance.
5. **Use the existing shapes.** The allowed cells come from an `MDSAreaGenerator` outline. Organic biomes default to `freeform` or `hybrid`, so areas have curved and slanted sides on the map. Built biomes default to `rectangle` or `irregular`. `shape` overrides the default.
6. **Avoid other rooms.** Cells taken by other rooms are excluded (`MDSAreaTools.occupied`).

The output, in paint cells, is: each node's cells and rect, each edge's door cell and direction, and any added corridor nodes. A `preview()` returns the same thing for the dialog, in the format `MDSAreaGenerator.preview` uses.

*As built in Phase 2* (`MDSDungeonLayout.layout(mission, box, taken)`, plain data like Phase 1). What changed from the design above, and why:

- **The tree is the mission's own.** The mission's tree passages (paths, gates, area doors, holders, payoff, boss) go first; loops and shortcuts are added last, and a passage is kept only when it joins two parts not yet joined. A spanning tree taken breadth-first over every passage sometimes used a loop and left a real path to be closed as one.
- **Breadth-first placement, backjumping to the parent.** Depth-first placement let one branch wrap round its parent and box in the next branch, and plain backtracking only moved the room before. Now each room's neighbours are placed right after it. A room with no place sends the search back to the room it is entered from, and every room placed after that one is placed again, within `budget` steps.
- **Loops are routed while placing.** As soon as both rooms of a loop are placed, its corridor is reserved: the cheapest path through free cells, where each bend costs 3 cells, so corridors run straight and each straight run is one corridor room. A place that leaves a loop with no way through counts as no place, so the backtracking covers loops too. Routing all loops at the end left most of them walled in.
- **Repair.** A loop still without a way after placing is routed again with every other corridor rerouted after it. If that fails too, the loop is **dropped**: listed in the result's `dropped`, at most `max_dropped` (1) per layout. Only loops, shortcuts and extra links between areas can be dropped. They are never needed to finish, and the tests check the laid-out map still passes `MDSDungeonLocks.verify`.
- **Room for corridors.** Rooms keep a one-cell ring free at the box edge and avoid pressing against rooms they have no passage to. A room with 3 passages is at least 2×2, and one with 4 at least 3×2. Smaller fallback sizes are tried only after every place for the wanted size.
- **Loops pull.** A room is drawn toward its loop partners, and a whole branch toward the far ends of loops leaving it, so the branch bends back and the corridor stays short.
- **Areas.** Each area gets a share of a region in the middle of the box, sized to the rooms (`spread` 4× their cells): a 120×80 box is far bigger than 40 rooms need, so shares of the whole box were out of reach. Places inside the area's share rank first; then a branch leading into a later area heads for it.
- **Directions.** Doors needing a climbing ability (double jump, wall jump, climb...) lead up or down where they can, and the boss and goal rooms lie level with the room before them.
- `MDSDungeonLayout.as_mission(mission, result)` turns the layout back into a mission (corridor rooms as rooms, doors as passages), so the same checks run on the laid-out map. `MDSDungeonMission.from_dict` makes that possible.

Not done yet: drawn outlines (`MDSAreaGenerator` shapes), `preview()`, and one-way drops leading down. These are Phase 3, where the layout meets the world.

**Measured** (`tests/test_dungeon_layout.gd`, 1,000 seeds each on 4.7.2):

| | Dungeon (20 rooms, 40×24) | World (3 areas, 40 rooms, 120×80) |
|---|---|---|
| Failed | 0 | 3 (0.3%) |
| One loop dropped | 0 | 7.3% |
| Corridor rooms each | 1.7 | 6.7 |
| Rooms outside their area's share | — | 8.3% |
| A room further than `saves_every` from a save | 14% | 56% |
| Time per layout | 18 ms | 190 ms |

Corridor rooms push some rooms further from a save. That is left to §3.8, which places saves again after layout, against the laid-out map.

### 3.4 Abstract verification

The generator builds an `MDSGraph` from the laid-out graph, without a world, and runs `MDSAnalysis`. All of the following must hold:

- Every room is reachable in some sphere.
- The goal is reached.
- No key is behind its own lock.
- Save distance is ≤ `saves_every`.
- The critical path length is inside `[min, max]`.
- No one-way door leads to a dead end without an exit.

It also scores **backtracking**, using `MDSAnalysis.get_ability_uses` and the sphere table:

- **Payoff per ability:** how many rooms in earlier spheres each ability opens. Each ability must open at least `min_payoff` (default 2) earlier rooms, so finding it sends the player back.
- **Return distance:** how many rooms the player crosses to reach what an ability opens. Long returns with no save or shortcut on the way count against the attempt.
- **Area revisits:** how many areas are entered in more than one sphere. In a world plan, most areas should be.

A hard check failing makes the attempt fail. The backtracking scores rank attempts that pass, so the generator keeps the one with the best payoff.

On failure the generator retries from step 1 with `seed_value + attempt`, up to `tries` attempts (default 32). It keeps the best-scoring attempt and reports what was relaxed if none passes all the checks.

### 3.5 Commit to the world

All of this runs under one `world.checkpoint()`:

1. Create the area if it is missing, using `MDSAreaGenerator.free_color` and `random_name` for a default name.
2. Create the rooms with `world.add_room` from their cells, the same way `build_rooms` does. Set `type`, `boss`, `grants` and `status: "blockout"`.
3. Make the doors with `MDSAreaTools.add_door`. Then set each gate's `requires` and `one_way` through `set_gate_value`.
4. Set `start_room` when the world has none, or when the user asks for it.
5. Store the generator's record on the area under `"dungeon": {version, seed, params, mission}`. Rebuild, Explain and Reroll a room's contents read it back later.

*As built in Phase 3* (`core/dungeon_generator.gd`, `MDSDungeonGenerator`):

- `generate(world, box, layer, area)` and `generate_world(world, box, layer)` plan first (mission, then layout, then the mission's checks again on the laid-out map, trying up to `tries` mission seeds) and make nothing unless the plan passes. Then everything happens after one `world.checkpoint()`.
- Rooms are the layout's rectangles, named from the area (`MDSAreaGenerator.room_base`), typed by role (`MDSDungeonLocks.ROLE_TYPES`), with `grants`, `boss` and `status: "blockout"`.
- Doors are `MDSAreaTools.add_door` on the exact cells the layout chose. The lock goes on the gate the passage is entered by. A one-way passage is a gate marked `one_way` into a landing gate (also `one_way`) that leads nowhere: the world's own structural one-way, which `MDSGraph.from_world` reads and the validator accepts without a warning.
- The start room is set only when the world has none (or `set_start`), so a dungeon added to an existing world doesn't move the player's start.
- Every area gets the `dungeon` record (with `area_index`), and every room a `generated` record `{seed, version, node, hash}`.
- `dry_run(world, box, layer, area)` plans against the world as it is and reports what would be made, replaced and kept.
- The report: `ok`, `areas`, `rooms` (mission node → room id), `entrance`, `goal`, `doors`, `skipped`, `removed`, `dropped`, `unmatched`, the mission's checks before and after layout, `attempts`, `issues`.

Ownership (§3.9) is in already: `is_owned` and `room_hash` (the room's map data without its gates, plus its scene file's bytes when it has one). Generating again over the same areas replaces untouched generated rooms, keeps the designer's in place (`skipped`), lays the new rooms around them, and lists the kept rooms' gates that now lead nowhere (`unmatched`). `force` replaces named rooms anyway.

MCP: `mds_dungeon_generate` (with `areas`, a world), with `dry_run` and `force`, in `mds_mcp_tools_world.gd`. Each call is one `mds_undo` step.

Not done yet: drawn outlines and organic area shapes (Phase 4, with biomes), `preview()` for the panel (Phase 6; MCP's `dry_run` covers agents), and `entry_from` (joining a new dungeon to an existing room).

### 3.6 Room interiors

For each room, the generator calls `MDSRoomPainter.generate_cave`. It picks the style from the room's role and its area's **biome**. A biome is a small data file (`res://.../biomes/*.json`, plain JSON like a cave profile) that sets:

- the interior style for each role
- a cave profile (`MDSCaveProfile`) for passage widths and shapes
- the tileset or depth style preset, and the decoration (`mds_room_decorate`, freeform scenery)
- hazard kinds, and enemy templates by sphere

The default biomes are organic. Built structures are one biome among several:

| Role | Cavern (default) | Overgrown | Flooded | Ruined structure |
|---|---|---|---|---|
| normal | `skeleton` | `skeleton`, wider passages | `skeleton`, low floors | `rooms` (BSP chambers) |
| hub | `skeleton` with a large chamber | `outdoor` (open, hills) | `skeleton` | `rooms` at depth 2 |
| corridor | `cave` (stroke) | `cave` (stroke) | `cave` (stroke) | `linear` |
| shaft | `cave` with ledges, or `linear` with wall climb when a wall-climb ability gates it | same | same | `linear` |
| boss, mini_boss, challenge | `arena` | `arena` | `arena` | `arena` |
| save, shop, treasure, secret | `skeleton` with low variance | same | same | `rooms` at depth 1 |

Users can add biomes by adding files. `mds_catalog` lists them.

### 3.6b Art and dressing: `core/dungeon_dressing.gd` (`MDSDungeonDressing`)

MDS already has every art layer a Silksong-style draft needs. None of it has to be new; the generator only has to choose it per biome and apply it. The biome file names one choice for each layer:

| Layer | What MDS has | How the generator uses it |
|---|---|---|
| Terrain | Tilesets (`mds_tileset_create`, cave and daylight palettes, or the project's own), freeform rock (`mds_room_convert`) | The biome's tileset. Biomes marked `freeform` convert rooms to freeform rock after the interior step, for painted, non-grid edges. |
| Background | The Background tile layer, animated backgrounds (`mds_catalog animated_backgrounds`), backdrops | Biomes that want parallax to show leave the Background layer empty, or fill it only deep in the rock. |
| Parallax | 11 presets (`deep_cavern`, `misty_forest`, `sunken_garden`, `ruined_city` and others), custom parallax scenes, parallax foregrounds | Set on the area (`mds_area_set parallax`), so every room of the area shares it. Boss rooms can use `boss_background`. |
| Stamps | Stamp sets from the project's asset packs (grass, moss, ferns, vines, crystals, roots, silhouettes, cliffs) | The `stamps` fill of `generate_cave` lays them along floors. `mds_room_stamp_path` lays cliff and ledge pieces along long floors and walls. |
| Freeform scenery | `mds_room_decorate_freeform`: hanging plants, floor plants, columns, arches, mounds, stalactites, foreground framing | Run on freeform rooms with the biome's stamp set and density. |
| Tile decoration | `mds_room_decorate`: grass, plants, stalactites, vines, moss | Run on every room. Generate cave already does it. |
| Foreground | The Foreground tile layer, parallax foregrounds, the freeform decorator's framing | Light framing in hubs and large rooms only, so it never hides the player's path. |
| Effects and light | Environment effects (fog, rain, spores, fireflies), weather, `darkness`, lights, depth style | Set per area from the biome, with more darkness in deeper spheres. |
| Audio | Area `music`, `boss_music` | Copied from the biome when it names any. |

The dressing step runs after the interiors (§3.6) and before population (§3.7), so objects are placed on the final floors. It is cheap to rerun on its own: "Reroll dressing" changes only art and keeps terrain and objects, which suits the draft-then-hand-edit workflow.

*As built in Phase 4* (`core/dungeon_biome.gd`, `MDSDungeonBiome`; `biomes/*.json`; `MDSDungeonGenerator.interiors`):

- **Biomes** are JSON files in `addons/.../biomes/` (cavern, overgrown, flooded, ruins), and a project adds or overrides them in `res://mds_biomes/`. Each names a tileset palette, a parallax preset, a background fill, a darkness range, a stamp set and category, a cave style for each style key (normal, hub, corridor, shaft, boss, small) and hazard kinds. Two palettes were added to `MDSTilesetFactory` (`flooded`, `ruins`), so each biome's rock looks different. A biome's tileset is made in the scene folder under `tiles/<biome>_tileset.tres`.
- **Style by role** follows the table in §3.6, with one change: the ruins hub uses `rooms` at depth 1, because depth 2 left hubs only 49% open (fix 5). Corridors taller than wide are shafts.
- **Hazard curve:** none in the first third of the spheres, then few, some and many in the last tenth. Safe roles (entrance, save, shop, goal, boss, treasure) never get hazards, and challenge rooms always get many. A small dungeon has few late rooms, so it can end up with no hazards.
- **Dressing:** the area gets the biome's parallax (and music when given). Each room gets its interior from `generate_cave` with a `none` background so the parallax shows (fix 1), the biome's stamps along floors (fix 2; fix 3 is met this way, with stamps on tile rooms rather than freeform conversion), and a darkness from its sphere. Freeform conversion, foreground framing and effects are not done yet.
- **Every room is room-checked** (`MDSRoomCheck`, as `mds_room_check` does) as it is made. A failing room is made again with another seed, and the second half of its 10 tries go through fallback styles (plain cave, outdoor, arena). Rooms that still fail are listed in `issues`, and `ok` is false. In 50 worlds of four biomes (2,867 rooms), every room passes, 5 of them in a fallback style; a world with interiors takes about 7 s.
- **Fixes in shared code found by room-checking generated rooms:**
  - `cave_skeleton.gd` crashed in a hall narrower than 12 tiles (pillars placed off its floor).
  - Door ladders (`MDSRoomPainter.door_ledges`): the climbing half beside each ledge is kept clear for `tall` rows each way, so cave rock can't narrow it to one player width. Under a top door, the ledges after the one moved off the edge row go one row further in, so they stay a step apart. In a room with doors in both floor and ceiling, each ladder goes halfway at most, so the two don't cross.
  - The room check (`MDSRoomCheck`) tries more jumps before it reports a climb, as a player would: exits are jumped at from several take-offs across the doorway, and a ledge up to one side is reached by rising straight up beside it and steering over once above it, taking off as far as the floor's real end (its sampled points stop 16 px short). Each jump is still simulated with physics.
- **MCP:** `mds_dungeon_generate` takes `biome` and `interiors`. With `areas` it makes a world: `mds_world_generate` was folded into it to keep the tool list under 100 KB. Scene and tileset writes go through the write guard, so one `mds_undo` removes the scenes too. A stamp set given as a path to `mds_room_generate` or `mds_area_generate_caves` is loaded, or reported in `warnings` when it can't be (fix 2).
- Screenshots: `docs/plans/dungeon_draft/phase4/`, the largest room of each biome in one generated world.

### Lessons from a sample built by hand

To see what the pipeline gives with today's tools, a 3-area, 25-room world was built by hand, following the stages above: `mds_area_generate` for each area, progression set by hand, Generate cave per area, arenas for the boss rooms, decoration, parallax per area, and objects. On the map graph, every room is reachable, there are 3 spheres and no softlocks. `mds_room_check` finds no errors in the 25 rooms and 4 notes (see lesson 9).

![Annotated map and four rendered rooms](dungeon_draft/overview.png)

The map is drawn from the world file. The room images are rendered by Godot from the room scenes with each area's parallax. They are not game captures: there is no player, HUD or camera smoothing.

What the run found, and what the generator must do about it:

1. *(Fixed in Phase 4.)* **The Background layer hides the parallax.** Generate cave always paints a Background fill (foliage by default), which covers the parallax completely. The first renders were all green tile walls. **Fix:** a biome can ask for no background fill, as §3.6b says.
2. *(Fixed in Phase 4.)* **Stamps given as a path are dropped.** The `stamps` fill of `generate_cave` only accepts a loaded `MDSStampSet`. Given a `res://` path, as MCP calls give it, it lays nothing and reports nothing. **Fix:** load the path (in the MCP tool and in the generator), and warn when a stamp set can't be loaded.
3. *(Phase 4: stamps on tile rooms.)* **Freeform decoration needs freeform rock.** `mds_room_decorate_freeform` placed almost nothing in tile rooms. **Fix:** convert biome rooms to freeform first, or use stamp paths on tile rooms.
4. **Doors between curved areas sit in the gap.** With freeform area outlines, the doors that `link_touching` makes between areas lie on the rooms' rectangles, outside both drawn outlines, so the map shows the areas apart. Mossy and Drowned didn't get a door at all, although their rectangles touch. **Fix:** layout (§3.3) keeps the outlines of linked rooms touching at their doors, and adds the door itself rather than relying on touching.
5. *(Fixed in Phase 4.)* **Large rooms come out mostly rock.** The skeleton style in a 1440×1296 hub left most of the room solid. **Fix:** hubs get a larger open share from the biome's cave profile, or a style with a large chamber.
6. **Abilities are resources, not ids.** `ability_pickup` needs the ability's resource path. **Fix:** the generator maps ability ids to the resources listed by `mds_catalog abilities`.
7. **There is no boss to place.** The boss room holds a scaled-up charger as a stand-in. **Fix:** a boss template, or a fight from the move recipes (open question 2).
8. **Regenerating terrain leaves objects where they were.** After a room was regenerated, `mds_room_fit_objects` made no edits, even where floors had moved. **Fix:** place objects after the final terrain only, as the pipeline order already says, and re-place them on reroll.
9. **The map's progression doesn't know a room's climbs.** `mds_room_check` reports 4 top exits that a plain jump can't reach. Two of them are behind wall-jump or double-jump doors, so they are fine. The two in Mossy_Overgrowth_04 are open doors: the player can drop in from above but can't climb back without an ability, which the map graph doesn't know. **Fix:** after the interiors, feed each room's reach (`climb_reach`) back into the graph. An exit that needs an ability gets it as a `requires`, and one that can't be climbed becomes one-way. Then verify again (§3.4), so the world's progression matches the real rooms.

Hazards follow the difficulty curve: `hazards` is none for spheres 0 and 1, rising to "many" in the last sphere and in challenge rooms. The existing reachability check (`climb_reach`, `MDSRoomHazards.joined`) keeps every gate reachable. A room whose interior fails is regenerated with the next seed, up to its own `tries`.

### 3.7 Population: `core/dungeon_populate.gd` (`MDSDungeonPopulate`)

Objects are placed through the same code `mds_room_place` uses, and then `MDSRoomDressing.fit_to_floor` and `declutter` tidy them up.

| What | Where | Object |
|---|---|---|
| Key | On an anchor in its key-holder room, which is the chamber farthest from the entry gate | `MDSPickup` with `item:<key>` |
| Ability | On a pedestal in its room | `MDSAbilityPickup` |
| Locked door | In the doorway of every gate that has `requires` | `MDSGateBarrier` |
| Save | In save rooms | `MDSBench` or `MDSCheckpoint` |
| Boss | In the boss arena, with arena doors | Enemy template, `MDSArenaDoor` |
| Secret wall | On the hidden edge | `MDSBreakable` |
| Treasure | In treasure rooms and at dead ends | `MDSCurrencyPickup`, `MDSHealthUpgrade`, `MDSManaUpgrade` |
| Enemies | Normal and challenge rooms | Counts grow with sphere and room area, and templates come from `mds_catalog enemy_templates`, weighted by depth |

Anchors come from the interior step: the `anchors` and `keep` sets of `MDSRectRooms.build`, and the standing cells of other styles. Nothing is put on a doorstep, on a ledge, or on the path a gate needs.

*As built in Phase 5* (`core/dungeon_populate.gd`, `MDSDungeonPopulate`; `MDSDungeonGenerator.populate`, on by default with `interiors`):

- **What goes where:**
  - **Grants:** an `MDSAbilityPickup` for an ability, with the Gameplay Kit's `gameplay/data/<id>.tres` when there is one (open question 6), else new data of that id. An `MDSPickup` with a key `MDSItemData` for `item:<id>`. Both go as far from the gates as the floor goes.
  - **Locked gates:** an `MDSGateBarrier` with the gate's `requires`, across the open run of the doorway a tile and a half in.
  - **Secrets:** an `MDSBreakable` wall across the doorway into a secret room.
  - **Benches** (`MDSBench`) in save rooms and the entrance, and an `MDSShop` in the shop, both near the middle of the floor.
  - **Boss:** an `MDSBoss` named after the room's `boss`, with its own `MDSEnemyData`. Its health grows with its sphere (lesson 7: no boss template, so a plain boss). It stands in an `MDSBossArena` the size of the room. The barrier on its way out needs `boss:<name>`.
  - **Treasure:** a health fragment or coins in treasure and secret rooms that grant nothing.
  - **Enemies:** in normal, hub, challenge and corridor rooms. How many depends on the room's area and its sphere (none required in the first fifth), and the kinds widen from walker and flyer to charger, turret and ambusher.
- **Floors:** objects stand on the room check's reachable surfaces, away from hazards and at least 112 px from a gate. In a room whose only reachable floor is a landing by a hole, they go as far from it as that floor goes, never within 56 px (the doorstep). This runs after the interiors (lesson 8).
- **Marked** `mds_dungeon_placed`, so a populate again (**Reroll contents**, `reroll_contents()`) replaces them and leaves the designer's objects. Reroll skips owned rooms and updates the hash of the ones it changes.
- **Room check:** it now sees through `MDSGateBarrier` and `MDSBreakable`, which are there to be opened. A shut barrier under a top exit had made the exit look unreachable.
- **Room size** (`room_size`, 1 to 4, added after Phase 6): the layout is made on cells `room_size` paint cells big and put back on paint cells (`scale_layout()`), so the same dungeon comes out that many times bigger each way; side doors go on the bottom row of their cell, floor and ceiling doors in the middle. At 2x and 3x (seed 7, 16 rooms) every room passes the room check.
- **Layout:** a boss room never falls back below 3x2 cells (`MDSDungeonLayout.BOSS_LEAST`); the demo's had shrunk to one cell.
- **Not done:** §3.8's repair (moving an object that fails a check) was not needed. No placed object failed, because the floors come from the room check. Charms, mana upgrades and mini bosses are not placed.
- **Verified:** `tests/test_dungeon_demo.gd` plays `examples/dungeon_demo` (42 rooms, 3 areas, 3 abilities, a key, 11 locked gates) in its own game scene with the Gameplay Kit and requirements enforced. It uses the demo's `game.tscn` rather than `game_fixture.gd`, whose world is fixed. The walk moves the player by placing it on pickups and in gates; the room check stands for the platforming. It checks:
  - every locked gate turns the player back with its barrier shut until the ability or key is found;
  - then the barrier opens and the gate lets it through;
  - each ability and the key is picked up and the Warden falls;
  - it backtracks through 9 rooms and reaches all 42 (70 room entries).

  `tests/test_dungeon_populate.gd` checks the contents, the placement, Reroll, Take over, Return and the dialog.

### 3.8 Concrete verification and repair

The generator runs `MDSWorldValidator.run` and `MDSRoomCheck` on every generated room, then repairs what it can:

- An object that fails `fit_to_floor` is moved to another anchor.
- A room whose gates don't join is regenerated.

It returns a report of `{areas, rooms, doors, locks, keys, spheres, critical_path, backtracking, issues, relaxed, attempts, skipped}`. `backtracking` holds the scores from §3.4. `skipped` lists rooms left alone because they were edited by hand (§3.9). Remaining issues are listed in the report and the Issues tab. They never fail silently.

### 3.9 Protecting hand edits

The generator makes drafts, and designers then rebuild rooms by hand. A reroll or rebuild must never destroy that work:

- **Generated rooms are marked.** Each one gets `status: "blockout"` and a `generated` record: `{seed, version, hash}`, where `hash` is a hash of the scene's tiles and objects right after generation.
- **Edited rooms are owned.** A room is owned by its designer when its `status` is no longer `blockout`, or when its scene's hash no longer matches. Changing the status in the panel is the explicit way to claim a room.
- **Rerolls skip owned rooms.** Reroll contents, Rebuild and `mds_area_generate_caves` leave owned rooms alone and list them under `skipped`. A `force` option overrides this, per room, and the panel asks first.
- **Layout changes respect owned rooms.** When a reroll changes the map layout, owned rooms keep their place and size, and the generator lays out around them, as it already does with occupied cells. If an owned room's doors no longer match the plan, the report lists the mismatch instead of moving the room.
- **Hand-off actions.** In the panel, "Take over room" sets the status to `art_pass` (one of the existing `MDSAnnotations.STATUSES`) and removes nothing. "Return to generator" clears ownership, so the next reroll can replace the room.
- **Progression stays checked.** Analysis and validation still run over owned rooms, so a hand edit that breaks a lock or strands a key shows in the Issues tab.

## 4. Robustness checklist

- **Determinism.**
  - Each stage takes the RNG `seed ^ hash(stage_salt)`.
  - Keys of dictionaries are sorted before every random choice, because Godot's dictionary order is insertion order, which differs after edits.
  - Every module has a `VERSION` const, following the convention in `MDSCaveSkeleton` and `MDSRectRooms`: when a change alters output, the old branch is kept.
  - Golden-seed tests pin the output.
- **Retries are bounded:** `tries` for steps 0 to 4, a per-room `tries` for step 6, and a total time budget. The result is always the best attempt plus a report, never an infinite loop.
- **All or nothing.** Steps 0 to 4 never touch the world. Step 5 runs inside a checkpoint. When step 6 or 7 fails hard (an exception or a missing tileset), the whole dungeon or world is undone with `mds_undo`, which the MCP's `mds_batch` already groups.
- **Constraint relaxation, in a fixed order:** drop secrets, drop shops, then reduce loops, then reduce keys, then shrink the size. Each relaxation is reported. Abilities and the boss are never dropped silently.
- **Small boxes.** The minimum box is checked before work starts, with a clear error, as `mds_area_generate` handles a full box.
- **Existing worlds.** Occupied cells are avoided. An optional `entry_from: {room, side}` joins the dungeon to an existing room with a door.
- **Performance.** Steps 0 to 4 should run in well under 100 ms for 40 rooms, and under 1 s for a world of 150 rooms. Steps 6 to 7 report progress per room the way `mds_area_generate_caves` already does.

## 5. Entry points

- **GDScript:**
  ```gdscript
  var gen := MDSDungeonGenerator.new()
  gen.seed_value = 7
  gen.size = Vector2i(14, 20)          # min, max rooms
  gen.abilities = ["dash", "double_jump"]
  gen.keys = 2
  gen.boss = "The Hollow Warden"
  var report := gen.generate(world, Rect2i(0, 0, 40, 24), 0, "The Sunken Keep")
  ```
  `gen.preview(size)` covers steps 0 to 4 only, for drawing. `gen.mission_only()` returns the graph for tests and MCP dry runs. A world is made the same way:
  ```gdscript
  var gen := MDSDungeonGenerator.new()
  gen.seed_value = 7
  gen.areas = [{"biome": "cavern", "size": 12}, {"biome": "overgrown", "size": 16}, {"biome": "flooded", "size": 14}]
  gen.abilities = ["dash", "wall_climb", "double_jump"]
  var report := gen.generate_world(world, Rect2i(0, 0, 120, 80), 0)
  ```
- **MCP:** a new `mds_dungeon_generate` tool in `mcp/tools/mds_mcp_tools_world.gd`. It takes `area, box, layer, seed, size, keys, abilities, required_abilities, boss, theme, loops, branching, secrets, shops, saves_every, patterns, shape, interiors (bool), populate (bool), entry_from, dry_run` and returns the report. `dry_run` returns the mission and layout and makes nothing. Given `areas, world_loops, one_way_links` (as built, the planned second tool `mds_world_generate` became this), it runs the world plan, then each area. It takes `force` (a list of owned rooms to replace anyway, §3.9). Optionally, a `mds_dungeon_explain` tool would return the critical path and sphere table for an existing dungeon area. The tool is listed in `docs/mcp_coverage.md` and in `mds_mcp_prompts.gd`.
- **Panel:** a "Generate dungeon" dialog next to Generate area in `world_panel.gd`. It has:
  - the parameters, with a seed and a dice button
  - a live preview of the rooms coloured by sphere, lock icons on the doors, and key, boss and save markers. The preview reuses Generate area's preview drawing.
  - Generate, which makes one undo step
  - Reroll contents, which reruns steps 6 to 8 with a new seed and keeps the layout. Owned rooms are skipped.
  - a World tab, for planning several areas: the area graph with biomes and the ability each one holds, then the map
  - Take over room and Return to generator, in the room's context menu (§3.9)
- **Example:** `examples/dungeon_demo/build_dungeon_demo.gd` builds a small playable world of three areas with three abilities. It also adds a screenshot to `docs/` and a README section.

## 6. Files

New:

- `core/dungeon_generator.gd`: the orchestrator, parameters and report, `generate()` and `generate_world()`
- `core/world_mission.gd`: the world plan of areas, links and abilities
- `core/dungeon_biome.gd` and `biomes/*.json`: biome data (cavern, overgrown, flooded, ruined structure)
- `core/dungeon_mission.gd`: the cyclic mission graph and patterns
- `core/dungeon_locks.gd`: assumed-fill key and ability placement
- `core/dungeon_layout.gd`: grid embedding, backtracking and corridor routing
- `core/dungeon_dressing.gd`: art and dressing by biome (§3.6b)
- `core/dungeon_populate.gd`: object placement by role
- `ui/dungeon_dialog.gd`: the panel dialog and preview
- `tests/test_dungeon_mission.gd` (the world plan and locks are tested there too), `test_dungeon_layout.gd`, `test_dungeon_generator.gd` (ownership too), `test_dungeon_interiors.gd` and `test_mcp_tools_dungeon.gd`: built. Later phases add their own.
- `examples/dungeon_demo/`

Changed:

- `mcp/tools/mds_mcp_tools_world.gd`: the new tool
- `mcp/tools/mds_mcp_tools_room.gd`: `mds_area_generate_caves` skips owned rooms
- `world_panel.gd`: the button and the room menu actions
- `core/room_painter.gd`: `generate_cave` writes the `generated` record and checks ownership
- `core/analysis.gd`: a `from_dict` or headless path, if `MDSGraph` needs one to analyse a scratch graph. Most of what is needed is already there.
- `docs/MDS_Objects_Guide.md`, `README.md`, `CHANGELOG.md`

## 7. Phases

| Phase | Deliverable | Done when |
|---|---|---|
| 1. Mission, world plan and locks | `MDSDungeonMission`, `MDSWorldMission` and `MDSDungeonLocks`, which are pure data, plus the backtracking scores | 1,000 seeds × 3 parameter sets all pass `MDSAnalysis`: goal reachable, keys before locks, no softlocks. In 3-area worlds, every ability opens at least `min_payoff` earlier rooms and most areas are entered in more than one sphere. Golden seeds are pinned. **Done:** `tests/test_dungeon_mission.gd` passes 1,000 seeds of each of the 3 sets on the first attempt, on Godot 4.6.1 and 4.7.2, in about 30 s. |
| 2. Layout | `MDSDungeonLayout` with backtracking and corridors, area boxes for the world plan, plus `preview()` | No room overlaps another or an occupied cell. Every edge and every area link has a door cell. The failure rate is under 1% on a 40×24 box with 20 rooms, and on a 120×80 box with 3 areas. **Done:** `tests/test_dungeon_layout.gd` passes 1,000 seeds of each (0% and 0.3% fail; a world may drop one optional loop, 7.3%), on Godot 4.6.1 and 4.7.2. Outlines and `preview()` move to Phase 3. |
| 3. Commit, ownership and MCP dry run | `generate()` and `generate_world()` through step 5, the `generated` record, and both MCP tools with dry_run and without interiors | The world validates. Gates carry `requires` and `one_way`. One `mds_undo` removes all of it. A reroll leaves an edited room byte-for-byte unchanged. **Done:** `tests/test_dungeon_generator.gd` (100 dungeons and 100 worlds commit; each validates with no errors or gate warnings, and its goal is reached with nothing locked away; locks and one-ways on the gates; one undo; ownership and `force`; same seed, same world) and `tests/test_mcp_tools_dungeon.gd` (dry run, the same as the class, one `mds_undo`), on Godot 4.6.1 and 4.7.2. Outlines move to Phase 4 and `preview()` to Phase 6. |
| 4. Biomes, interiors and dressing | Biome files, style by role and biome, hazard curve, §3.6b dressing, and fixes 1 to 3 and 5 from the sample run | `mds_room_check` passes on every room of 50 generated worlds. Each default biome looks distinct in a rendered screenshot, with its parallax visible and its stamps placed. **Done:** `tests/test_dungeon_interiors.gd` (pass `-- 50`: all 2,867 rooms of 50 four-biome worlds pass `MDSRoomCheck`; biome files, palettes and parallax; style by role; the hazard curve; darkness; open hubs; stamps; determinism; a taken-over room's scene kept) and `test_mcp_tools_dungeon.gd` (interiors through MCP, undone in one step). Renders of each biome in `docs/plans/dungeon_draft/phase4/`. |
| 5. Population | Keys, abilities, barriers, saves, boss, enemies, secrets | Headless play of `examples/dungeon_demo` via `game_fixture.gd`: a scripted walk along the critical path picks up each ability and key, goes back through earlier areas, and opens each barrier. **Done:** `tests/test_dungeon_demo.gd` (with the demo's own game scene) and `tests/test_dungeon_populate.gd`; see "As built in Phase 5". |
| 6. Panel UI and docs | Dialog, World tab, preview, Reroll contents, Take over room, docs, example, changelog | Manual check in the editor, a screenshot, and an entry in the release notes. **Built:** `MDSDungeonGenerateDialog` (map context menu > Generate dungeon here...) with a live preview by sphere, locks and marks; Take over, Return to the generator and Reroll contents in a generated room's context menu; README sections, a changelog entry and `examples/dungeon_demo`; screenshots in `docs/plans/dungeon_draft/phase6/`. **Not done:** the World tab's area graph, and the manual check in the editor. |

Each phase is its own PR, and every phase keeps `tests/run_all.tscn` green.

## 8. Open questions

1. **Key items.** Should a key be an `item:` (consumed by `MDSGateBarrier`) or an ability-style key that is never used up? The plan assumes `item:` for "small keys" and abilities for "boss key" or "big key". This needs confirming.
2. **Boss.** Is a fight from `mds_fight_edit` or the move recipes generated, or does the generator only place an enemy template and the arena doors?
3. **Biomes and art.** Should a biome also make its tileset (`mds_tileset_create` presets) and parallax, or only pick from tilesets the project already has?
4. **Layers.** Can areas sit on different map layers, joined by stairs or elevators, or does v1 keep the world on one layer?
5. **Ability list.** Should the generator only use abilities the player scene already has (dash, double jump, wall climb and so on), or allow made-up ability names for planning, flagged until they exist?
6. **Ownership by hash.** Is a scene hash a good enough signal that a room was edited, or should only the status count, so that small fixes don't stop rerolls?

## 9. Later

- **Runtime generation:** an `MDSWorldGame` mode that runs steps 1 to 7 at load time from a seed, for roguelike runs. This needs steps 6 and 7 to work without the editor-only painter paths.
- **Learned profiles:** measure hand-made dungeons, as `MDSCaveStats` and `MDSCaveProfile` do for caves, and generate dungeons to match their numbers, such as loop count, branch depth, the critical-path share and backtracking payoff. A designer's own finished areas would then steer the drafts for the rest of their world.
- **Regenerate around owned rooms:** once several rooms are hand-built, regenerate the rest of an area so that it fits them, keeping the owned rooms as fixed points in the mission graph.
