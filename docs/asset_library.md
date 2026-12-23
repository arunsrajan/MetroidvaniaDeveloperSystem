# The Asset Library listing

The plugin is asset 5523 on the [Godot Asset Library](https://godotengine.org/asset-library/asset/5523). This is the text of its listing, kept here so the next release starts from it.

## Releasing an update

1. Merge a `release/<version>` pull request that sets the version in `addons/MetroidvaniaDeveloperSystem/plugin.cfg` and `addons/MDS25D/plugin.cfg`, the README, the addon's README and `CHANGELOG.md`.
2. Tag its merge commit `v<version>` and make a GitHub release from the tag, with the changelog's entries since the last release.
3. On the asset's page, sign in and choose **Edit**. Change **Version** and **Download Commit** (the merge commit's full hash), and the description if the plugin gained something. A moderator reviews the edit before it shows.

The download is GitHub's archive of that commit. `.gitattributes` keeps it to `addons/`, `asset_packs/`, `examples/`, `docs/` and `tools/`. The GitHub release also carries the same archive as `MetroidvaniaDeveloperSystem-<version>.zip` (`git archive --prefix=MetroidvaniaDeveloperSystem-<version>/ v<version>`).

## Fields

| Field | Value |
|---|---|
| Asset name | Metroidvania Developer System |
| Category | 2D Tools |
| Godot version | 4.6 |
| Version | 3.7.0 |
| Repository host | GitHub |
| Repository URL | https://github.com/arunsrajan/MetroidvaniaDeveloperSystem |
| Issues URL | https://github.com/arunsrajan/MetroidvaniaDeveloperSystem/issues |
| Download Commit | the merge commit of the release pull request |
| Icon URL | https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/docs/icon.png |
| License | MIT |
| Previews (images) | https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/docs/generated_areas.png<br>https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/asset_packs/sunken_gardens/preview/demo.png<br>https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/docs/gameplay_demo.png<br>https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/docs/map_and_room_view.png<br>https://raw.githubusercontent.com/arunsrajan/MetroidvaniaDeveloperSystem/main/docs/srp_looks.png |

## Description

```text
Metroidvania Developer System turns the Godot editor into a workbench for metroidvania games. Draw the map, paint the rooms, give them atmosphere, build the gameplay and the boss fights, check that every path works, and play it, without leaving the editor. It works on its own or with MetSys.

Map
- Draw irregular rooms on a free world map, or drop your scenes on it. Connect them with Hollow Knight-style named gates and group them into colored areas.
- Generate whole areas from curved, slanted or blocky outlines. They split into rooms with doors, and caves are carved through all of them with paths you can walk and backtrack.
- Generate a dungeon, or a world of 2 to 6 connected areas, planned around the abilities, keys and levers that open the way, with a preview, and with playable room scenes if you want them.
- Import a map from a picture, even one drawn with no grid, and merge rooms.
- MetSys mode works on MetSys' own grid map instead.

Rooms
- Paint terrain (autotiled), background, decorations and foreground in a Room view, for one room or a whole area at once.
- Add curved freeform rock and stamps, place tiles anywhere at any angle, or trace a room from a drawing.
- Lay stamps along a drawn path that turn with slopes and stack up cliffs, and make them solid ground or one-way platforms.
- Animated objects: trees, bushes, banners and lamps that sway all the time or when the player passes through.
- Generate a cave, an outdoor room or an arena that fits the room's shape.

Atmosphere
- 30 shader effects, by area or by drag and drop:
  - weather: dust storms, rain, lightning, snow, fog;
  - hazards: steam vents, lava, waterfalls, falling rocks;
  - Silksong-style scenery: silk threads, wisps, cobwebs, hanging moss, swaying grass, void tendrils.
- Moss, grass, tendrils and webs react to the player.
- Backgrounds: parallax backgrounds and foregrounds, 20 animated shader styles, 20 creature backgrounds for boss rooms, and 40 gothic and sci-fi machinery backgrounds.

Gameplay
- A Gameplay Kit: a player with tunable movement, abilities, combat, enemies, bosses, money, inventory, equipment, benches to save at, and the game's UI.
- Movement from wall jumps, grapples and glides to cling grip, flying, wall runs, rope swings, slowed time and a shadow to jump back to.
- Puzzle rooms: rewind, rising ground, switches in sequence, time loops, and a save after each solved puzzle.
- Platforms and elevators, timed hazards (saws, lasers, fire jets, crushers), secret covers and shortcut doors.
- Quests, cutscenes (with video), status effects, enemies that find a way round walls, and a sound bank.
- Your game's text can be translated and exported as a .pot file.
- Character animations from spritesheets, single pictures or Aseprite files, frame by frame.
- 30 attack effects and hurt particles.
- Saving and continuing, a minimap, and a pause menu map with the player's own pins.

Rendering (optional)
- MDS-SRP, a 2D render pipeline: glow, lights with shadows, fog, god rays, water, color grading and retro styles, with 17 ready-made Looks per world, area or room.
- MDS 2.5D, a second add-on: the same 2D game drawn in 3D, with 3D rooms, models, water and backgrounds.

Fights
- Bosses and enemies fight with moves put together in the inspector or in code: dashes, leaps, strikes, zones, shots, summons, guards and more, in sequences, picks and phases, with conditions and cooldowns.
- A library of 151 ready-made moves with shader looks (fire, ice, lightning, void...), 20 combat styles for enemies and bosses, six recipes to start from, and a Fight editor that shows a fight as a graph and lights it up while the game runs.

Checks
- Physics checks of every room: gates you can reach, headroom, climbs.
- Progression and backtracking analysis, save distance, map validation and stats.
- Playtest heatmap of deaths and time spent in each room.
- Exports: JSON, PNG, Graphviz and a Markdown design document.

Play
- MDSWorldGame runs the world: room-to-room transitions, gates and barriers, fast travel, saved exploration and defeated enemies.
- A camera made for irregular rooms, with auto zoom and Phantom Camera support, and a camera director for fights.
- Area titles, music, objectives, dark rooms with lights, 2.5D depth and an in-game map.
- Play from here starts the game in any room.

AI tools
- An MCP server, off by default, lets Claude Code and other AI tools build with the plugin: worlds, rooms, gameplay objects and fights, with undo and three permission tiers.

Three optional art packs are included, Mossgrove, Sunken Gardens and Painted Parallax. Godot 4.6 or newer, tested on 4.6.1 and 4.7.2. MIT license. Full documentation: https://github.com/arunsrajan/MetroidvaniaDeveloperSystem
```

## The Godot Asset Store

The [Asset Store](https://store.godotengine.org/) is what the editor searches from Godot 4.7 on; Godot 4.6 still uses the Asset Library. The Asset Library is deprecated and will become read-only, and nothing moves over by itself, so the plugin needs a listing in both. Its rules: [guidelines](https://store.godotengine.org/guidelines/) and [how to submit](https://docs.godotengine.org/en/stable/community/asset_store/submitting_to_asset_store.html).

| Field | Value |
|---|---|
| Name | Metroidvania Developer System |
| Type | Addon |
| Summary | Build metroidvanias in the editor: draw the world map, paint rooms, add atmosphere, abilities and boss fights, and check that every path works. |
| Description | the text above |
| Tags | metroidvania, 2d, platformer, level editor, map, procedural generation (use the store's own spelling where a tag exists) |
| License | MIT |
| Source code | https://github.com/arunsrajan/MetroidvaniaDeveloperSystem |
| AI usage | must be filled in: the store requires saying what AI made and how it was used, code and art |
| Thumbnail (16:9) | `asset_packs/sunken_gardens/preview/demo.png` (1600 x 900) |
| Screenshots | `docs/gameplay_demo.png`, `docs/open_world_demo.png`, `docs/generated_areas.png`, `docs/map_and_room_view.png`, `docs/srp_looks.png`, `docs/creature_backgrounds.png` |
| Version | 3.7.0 |
| Minimum Godot version | 4.6 |
| File | `MetroidvaniaDeveloperSystem-3.7.0.zip` from the GitHub release |
| Changelog | the release's summary, linking to the GitHub release |
