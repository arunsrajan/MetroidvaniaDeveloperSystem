# Metroidvania Developer System

[![Tests](https://github.com/arunsrajan/MetroidvaniaDeveloperSystem/actions/workflows/tests.yml/badge.svg)](https://github.com/arunsrajan/MetroidvaniaDeveloperSystem/actions/workflows/tests.yml) Version 3.7.0 ([changelog](CHANGELOG.md))

A Godot 4 editor plugin that turns your metroidvania's world into a design workbench. Draw irregular rooms on a world map, or generate and paint whole areas that split themselves into rooms with doors, and drag areas together to connect them. Paint each room's terrain, freeform rock and decorations (or trace them from a drawing), bring rooms to life with weather, hazards, parallax and animated backgrounds (dust storms, rain, lightning, snow, steam vents, lava, waterfalls, silk threads, will-o'-wisps, void tendrils, cobwebs, distant mountains and cities, auroras, nebulae, a blood moon over a boss fight, glowing bees, spiders, birds and owls watching it, giant clockwork and castle spires, alien reactor cores and specimen tanks turning far behind...), then play it with room-to-room transitions and a camera made for irregular rooms. It also covers room and boss labels, ability gates, progression and backtracking analysis, map validation, and exports you can share with your team.

Every class and node of the plugin starts with `MDS` (`MDSWorldGame`, `MDSGate`, `MDSFreeform`...), and so do its metadata, groups, files and settings (`mds_stamp`, `*.mdsworld.json`, `metroidvania_developer_system/...`). Before 3.0 the classes started with `IDP`, from the plugin's first name, Interactive Dev Panel, and before 3.1 the data did: see [Upgrading from 3.0](#upgrading-from-30-idp-data-to-mds) and [Upgrading from 2.x](#upgrading-from-2x-idp-to-mds). Projects made with the old names still load.

It has two modes, switched from the first drop-down in the tool panel:

| | **MetSys mode** | **Non-linear mode** |
|---|---|---|
| Map | MetSys' grid map (`MapData.txt`) | Free-form world map, like Hollow Knight's |
| Rooms | Cells painted in the MetSys editor | Drawn on the map or dropped in as scenes, any size and shape |
| Connections | MetSys passages | Named gates (`left1`, `right1`, `door1`...) like Hollow Knight transitions |
| Saved in | `MapData.mds.json` (annotations next to `MapData.txt`) | `*.mdsworld.json` |
| Game runtime | MetSys' `MetSysGame` | Built in: `MDSWorldGame`, `MDSGate`, `MDSWorldMapView` |
| Needs MetSys | Yes | No |

Both modes share the analysis: progression spheres, backtracking, save distance, routes, topology, validation, stats and exports.

**Objects guide:** every MDS object you use in a game, from the most important to the least, with how to add it in the Godot editor, how to use it, and every Inspector property with its default: [Markdown](docs/MDS_Objects_Guide.md) · [PDF](docs/MDS_Objects_Guide.pdf).

## Requirements

- Godot 4.6 or newer (tested on 4.6.1 and 4.7.2; older 4.x versions are untested)
- **MetSys** 1.6 installed and enabled, for MetSys mode only

## Installation

The addon lives in `addons/MetroidvaniaDeveloperSystem/`, so it installs into any Godot project in the usual way:

- **From the editor's AssetLib tab or a GitHub ZIP:** download it, keep `addons/MetroidvaniaDeveloperSystem/` checked and install. The optional art packs in `asset_packs/mossgrove/`, `asset_packs/sunken_gardens/` and `asset_packs/painted_parallax/` come with it; uncheck them if you don't need them.
- **By hand:** copy `addons/MetroidvaniaDeveloperSystem/` into your project's `addons/` folder, and the packs you want from `asset_packs/` into `asset_packs/`.
- **MDS 2.5D (optional):** `addons/MDS25D/` is a second add-on that draws the same 2D game in 3D. Copy it too and see [its README](addons/MDS25D/README.md), which starts with [Your first 2.5D room](addons/MDS25D/README.md#your-first-25d-room). The guide to biomes, hand edits and baking is [Procedural 2.5D rooms](docs/MDS25D_Procedural_Rooms.md).

Then enable **Metroidvania Developer System** in **Project Settings > Plugins**. A **MetDevSys** tab appears at the top of the editor, next to 2D / 3D / Script. Without MetSys installed, it starts in non-linear mode.

This repository is also a Godot project: open its `project.godot` to try the plugin with the Mossgrove demo scenes.

### Detaching and docking

The **⧉** menu in the tool panel's title row moves MetDevSys at any time, without restarting:

- **Detach to floating window:** its own window, for a second monitor. Its size and position are remembered per project.
  - While detached, the MetDevSys tab shows **Dock MetDevSys back here**.
  - Closing the window docks the panel back.
- **Dock in main screen:** the MetDevSys tab next to 2D / 3D / Script.
- **Dock on the right** or **Dock in bottom panel:** an editor dock.

The choice is saved in `metroidvania_developer_system/placement`. To have no MetDevSys tab at all, set `metroidvania_developer_system/use_main_screen` to `false` and re-enable the plugin.

**Everything fits the screen.** Detached, docked or on a small display, MetDevSys stays within the screen:

- The floating window is never bigger than the usable screen. A remembered size or position that no longer fits, after a resolution change or with a monitor unplugged, is pulled back onto the screen.
- The panels shrink with the window. Below their usual width, the tool panel folds to its strip and the side tabs and canvas give up room first.
- Dialogs (World settings, Trace drawing, Generate area, Convert, Decorate...) are at most 92% of the window they open over. What doesn't fit scrolls, and they open centred over that window.

![MetDevSys detached into its own window](docs/floating_window.png)

### Layout

Like MetSys' own editor, MetDevSys keeps its buttons in a **tool panel on the left** and gives the rest of the screen to the map:

- **Left: the tool panel.** It is split into foldable sections:
  - **World** or **Map**: mode switch, map or world file, Scenes/Scan, Export and **Side tabs**.
  - **View** (non-linear mode): Map view or Room view.
  - **Map tools**: Select, Room, Extend, Gate, Pin, Paint, Erase, Area, Generate and Paint area, plus brush size, Auto doors, **Merge rooms** and Undo/Redo.
  - **Map display**: layer, style, color mode, what to show on the map, and zoom.
  - **Markers**: the marker filters.
  - **Room painting**: shown instead of the map sections while the Room view is open.

  Click a section's title to fold it; **«** collapses the whole panel to a thin strip.
- **Middle: the canvas.** It shows the map or the Room view.
- **Right: the tabs.** Rooms, Scenes, Inspect, Areas, Progress, Issues, Stats and, in the Room view, Tiles. Untick **Side tabs** to hide them for a full-width map, or drag the splitter.

### Language

The language button in the tool panel's title row (a translation icon and the language's code, such as `EN`), next to the **⧉** menu, sets the language of MetDevSys: its tool panel, tabs, dialogs, tooltips and the names in its pickers. The choice applies at once, without rebuilding anything, and is kept for you in every project (the Editor Setting `metroidvania_developer_system/language`), whatever the editor's own language is.

- **Auto** (the default) follows the editor's language (Editor Settings > Interface > Editor > Editor Language) to the nearest language in the menu, and is English when there is none.
- Each language is named in its own words, then in English, so you can find yours when the panel is in a language you don't read. **(beta)** after a name means a machine translation that no native speaker has reviewed yet.
- A text a language doesn't have yet shows in English. Not translated: the Inspector and the editor's own file dialogs (they follow the editor's language), and the MCP server (it answers AI tools in English). The game kit's text inside games has its own language, the player's: see [The game in the player's language](#the-game-in-the-players-language).

| Language | Code | Status |
|---|---|---|
| Russian (Русский) | `ru` | beta |
| Hindi (हिन्दी) | `hi` | beta |
| Tamil (தமிழ்) | `ta` | beta |

More languages are added as their translations are done; the list is in `addons/MetroidvaniaDeveloperSystem/ui/l10n.gd`. To fix a translation or add a language, see [the locale folder's README](addons/MetroidvaniaDeveloperSystem/locale/README.md).

---

## Non-linear mode

![Non-linear world map, colored by area](docs/nonlinear_map.png)

Draw the world the way it will be seen by the player: rooms of any size and shape, placed anywhere, grouped into colored areas, connected by named gates. There is no grid of cells to map rooms onto; each room *is* its scene, placed on the map at its real size.

### How the format works

The world file borrows proven designs:

- **Free world layout** (LDtk's *Free* layout, Tiled's `.world` files): every room is a scene at an x/y position in world pixels.
- **Hollow Knight transitions**: each room has named gates (`left1`, `right2`, `top1`, `bot1`, `door1`); each gate stores its target room and the entry gate there. A gate whose target doesn't lead back is a one-way transition (a drop, a collapsing floor).
- **Hollow Knight map zones**: rooms belong to named, colored areas.

```json
{
  "format": "mds_world", "version": 1, "name": "Pharloom",
  "settings": {"grid": 32, "default_room_size": [1152, 648], "save_distance_warn": 4},
  "layers": ["Main"],
  "areas": {"The Greenhouse": {"color": "#5b6fd6", "map_zone": "GREENHOUSE"}},
  "rooms": {
    "Greenhouse_01": {
      "scene": "uid://b3x...", "scene_path": "res://rooms/greenhouse_01.tscn",
      "area": "The Greenhouse", "layer": 0,
      "origin": [4608, 1296],
      "rects": [[0, 0, 1152, 648], [1152, 324, 576, 324]],
      "gates": {
        "right1": {"pos": [1728, 580], "side": "right", "to": "Greenhouse_02", "to_gate": "left1", "requires": ["dash"]}
      },
      "type": "boss", "boss": "Moss Mother", "status": "blockout", "grants": [], "notes": ""
    }
  },
  "links": [], "pins": [], "start_room": "Greenhouse_01"
}
```

- `origin` is where the scene's (0, 0) sits on the world map.
- `rects` and gate `pos` are in the scene's own coordinates, so they line up with the nodes in the scene.
- Scenes are stored by UID (with the path for readability), so moving files never breaks the map.
- It's plain JSON: easy to diff and merge, and your game can read it at runtime.

### Getting started

In the world picker (tool panel, World section):

- **New world...** creates an empty `.mdsworld.json`.
- **Import from MetSys map...** converts a MetSys map (with your annotations) into a world. Cells merge into rectangles, and passages become named, connected gates.
- To see a bigger example, copy [`examples/demo.mdsworld.json`](examples/demo.mdsworld.json) into your project and open it.

Then:

1. **Draw rooms** with the **Room** tool (`R`): drag a rectangle. It snaps to the world grid. Or draw them at their real size in the **Full view** (rectangles, ellipses, polygons, curvy outlines), then **Generate map** (see [Full view](#full-view-every-room-at-its-real-size)).
2. **Or place scenes**: drag `.tscn` files from the FileSystem dock onto the map. Each becomes a room sized to its terrain, and gate nodes in the scene become map gates. Dropping one scene on a room that has none assigns it.
3. **Shape rooms** with **Extend** (`E`) to add rectangles (L, T, U shapes...) and the resize handles. With several rooms selected (Ctrl+click them, in Extend too), the box drawn is shared out: each room extends with the part of it nearest to it, so a box under a row of rooms extends each downwards, in one undo step.
4. **Connect rooms** with the **Gate** tool (`G`): click a room's edge to add a gate, then drag from one gate to another gate (or to a room edge, which creates the gate for you). **Scenes > Auto-connect facing gates** pairs every facing, unconnected gate that's close enough.
5. **Group rooms into areas** in the **Areas** tab: pick colors, map-zone ids, and which area new rooms join. Drag area names on the map to reposition them.
6. **Create the scenes**: double-click a room without a scene (or right-click > **Create scene...**). You get a new scene with `MapBounds` guides showing the room's shape and one `MDSGate` per gate, and it opens in the editor. **World settings** can point to your own scene template.

### Drawing like MetSys

The **Drawing** list at the top of the Map tools section picks how the tools draw. Switch any time: the rooms already on the map stay exactly as they are, whichever way they were drawn, and the choice is remembered per project (not in the world file).

- **MDS (free-form)**, the default: what the steps above describe. Rooms of any size on the world grid and the paint cells, any shape.
- **MetSys (map cells)**: the map is a grid of cells a screen each (the world's default room size), drawn like in MetSys' own editor.
  - **Room** (`R`): left-drag a box of cells to draw a room (a click draws one cell); right-drag erases the cells under the box from any room (a room left with none is removed; a right-click without a drag still opens the menu). Cells another room has are left out: rooms don't overlap.
  - **Gate** (`G`): click near the border of a cell for a passage, as MetSys does: between two rooms, a door on each side, connected; on a room's outer wall, a door to nowhere (for a room you'll draw beyond it). Click it again to take it out. Dragging from a gate to another still connects them.
  - **Paint** (`B`) and **Erase** (`X`) go a cell at a time (the brush size counts cells); with them, the right button erases too.
  - **Extend** (`E`) adds the box's free cells to the selected room; **Select** moves and resizes rooms by whole cells, and the arrows nudge a cell.
  - The map shows the cells' grid (and the paint cells, faintly, while painting).

### Painting the map, then dropping scenes in

You can design the whole map before any scene exists, the way a hand-drawn metroidvania map is sketched, and fill it with scenes afterwards.

1. **Pick a style** in the **Style** drop-down (Map display section). This is the tileset rooms are drawn with, tinted by each area's color, and the in-game map (`MDSWorldMapView`) uses it too. The choices are:
   - **Hand-drawn (double line)**, the default: light border band, dark inner line, tinted fill.
   - **Glowing areas (atlas)**: each area one translucent shape with a rim glowing in its color, faint lines between its rooms, and its name across it, like a hand-made fantasy map.
   - **Blueprint**, **Chunky pixel**, or **Flat**.
   - **Any MetSys map theme** (Exquisite, SotN, AoS...). Walls and corners come from the theme, and gates show as the theme's passages.
   - **Custom tileset PNG...**: your own tileset (see below).
2. **Pick an area** in the Areas tab (**Use for new rooms**) so painted rooms get its color.
3. **Paint** with the brush (`B`), in cells of the world's paint grid, shown while painting:
   - drag on empty space to paint a new room;
   - start a stroke inside a room to grow it (L, T and U shapes are fine);
   - hold **Shift** to start a separate room next to another one;
   - the brush never paints over another room;
   - with **Auto doors** on (Map tools section), a room painted onto rooms of its area gets a door to each of them;
   - `[` and `]` (or **Brush** in the Map tools section) change the brush size.
4. **Erase** (`X`) removes cells from any room. A room erased completely is deleted.
5. **Add doors:** **Scenes > Add doors between touching rooms** puts a connected gate pair on the longest shared edge of every pair of touching rooms.
6. **Drop scenes in:** drag scenes from the **Scenes** palette tab (with thumbnails, hiding scenes already placed) or from the FileSystem dock onto a painted room. The room keeps its painted shape, the scene's (0, 0) goes to the room's top-left corner, and a generated name (`Room_03`) becomes the scene's name. Dropped on empty space, a scene becomes a new room sized to its terrain. Rooms without a scene can also get a brand new one with **Create scene...**.

The paint grid defaults to a quarter of the default room size. Change it in **Scenes > World settings > Paint cell**. Painting stores ordinary rectangles, so painted and dragged rooms mix freely. Painting a room that was sized from an off-grid scene snaps its shape to the paint grid.

![Map styles](docs/map_styles.png)

![Hand-drawn style up close](docs/map_style_closeup.png)

**Custom tilesets.** **Style > Save tileset template PNG...** writes the current built-in tileset as a starting point. Edit it, then choose **Style > Custom tileset PNG...** to use it. The layout is 4 columns x 5 rows of square tiles:

- Tiles 0-15 are indexed by which sides of the cell are room edges: 1 = top, 2 = right, 4 = bottom, 8 = left. Tile 0 is a cell inside a room; tile 15 is a lone cell.
- Row 5 holds the inner corners of concave shapes: top-left, top-right, bottom-right, bottom-left.
- Draw in white and grays: tiles are multiplied by the area color.

### Generating and painting areas (hybrid maps)

Sketch a whole area at once, the way a fantasy map's regions are drawn. An area's outline can mix curves, slants and straight sides. MDS splits it into rooms, some rectangles and some irregular, and puts the doors between them. Areas are then handled as one piece: select one, name it, and drag it against another area to connect the two.

![Generated areas in the glowing style](docs/generated_areas.png)

**Generate (`N`).** Drag a box on the map, or use **Areas tab > Generate...** or right-click empty space > **Generate area here...**. A dialog sets up the area and previews it as you change it:

- **Name** and **Color**. A random name (*The Ashen Depths*) and a color unlike the other areas' come filled in. An existing area's name adds the rooms to that area.
- **Shape:**
  - **Rectangle or square**: the whole box.
  - **Irregular blocks**: rectangles joined together.
  - **Freeform (curvy)**: a smooth blob with corridors reaching out.
  - **Hybrid**: a curvy blob with halls and towers sticking out of it, and corridors.
- **Sides:** these work on every shape. With both at 0, the sides are straight and the corners sharp.
  - **Curves**: the share of the outline's corners rounded into curves, and of the corridors that wind like pipes.
  - **Slants**: the share of corners cut on a slant, of blocks with one slanted side, and of corridors that run straight and turn at angles.
- **Rooms:**
  - **Smallest room** and **Largest room**, in paint cells.
  - **Irregular rooms**: the share joined with a neighbour into L, T and U shapes.
  - **Shafts**: tall, narrow rooms.
- **Doors:**
  - Every room can be reached: the doors form a random tree over the rooms.
  - **Loops** adds doors between some of the other neighbouring rooms.
  - A side door goes on the lowest row two rooms share (a corridor's floor). Rooms that only meet at a floor or ceiling get a door in the middle of it.
- **Ragged outline**, **Corridors**, and a **Seed** (**New** for another layout).
- **Connect to the areas it touches**.

Cells other rooms already cover are left out, so a box dragged over a corner of another area fills only the free space.

**Curved and slanted sides on the map.** Rooms are still made of rectangles: the game, the camera, gates and painting use them. A room on a curved or slanted side also keeps its part of the area's outline as its **outline on the map** (`shape` in the world file).

- Every map style draws it, and so does the in-game map (`MDSWorldMapView`).
- Clicks and hovering follow it.
- The Room view draws it in cyan over the room and shades what lies outside it.
- **Generate cave** and **New variation** follow the outline: the cave stays inside it and rock fills the rest of the rectangles, so its walls take the curves and slants. Background is painted only behind the cave. **Fill background** and **Auto-decorate** stay inside the outline too.
- **Fill outside shape**, and **Create scene** with a fill style set, fill outside the outline instead of outside the rectangles.
- Painting or erasing cells keeps the curves where the room still is. Cells added come in square.
- Doors go where both rooms' outlines reach.

In code: `MDSWorld.get_room_shape(id)`, `set_room_shape(id, polygons)` (empty: drawn as its rectangles) and `room_at(pos, layer, true)`.

**Paint area (`M`).** Paint with the brush: when you let go, the stroke becomes rooms with doors between them.

- Started on empty space, it makes a new area, or adds to the area marked **Use for new rooms**.
- Started inside an area, it grows that area, joined to it by a door.
- Its corners are rounded and slanted like a generated area's (**Curves** and **Slants**, as last set in the Generate dialog).
- `[` and `]` change the brush size.

**Area (`A`): an area as one piece.**

- **Click** a room to select its whole area: outlined, with its name and room count. A room in no area is a piece of its own.
- **Drag** to move the area with its rooms, gates and name.
  - It moves cell by cell and never passes through another area: it stops against it, and slides along it when only one direction is blocked.
  - Let go touching another area, and the two connect: one door where the two rooms sharing the most edge meet.
  - These doors carry `auto_link`. Drag the areas apart and the door is taken out again.
- **Arrow keys** nudge it a cell, the same way.
- **Double-click** renames it. The Areas tab's **Name** field and **Select on map** button work too.
- **Delete** removes its rooms. Everything is one step of undo.

**With the Select tool (`V`)** you can move whole areas too, without switching tools:

- **Click or drag an area's name** on the map: the whole area is selected and moves, stopping against its neighbours and connecting to them, as with the Area tool. Double-click the name to rename the area. **Alt+drag** the name moves only the name.
- **Alt+drag any room** to move its whole area.
- **Once an area is selected** (by its name, or picked in the **Areas tab**), dragging any of its rooms moves the whole area. A click on one of its rooms without dragging selects just that room again.
- With an area selected, the **arrow keys** nudge it and **Delete** removes its rooms.

In code, `MDSAreaGenerator` makes areas and `MDSAreaTools` moves and connects them. Both are in `core/` and need no editor:

```gdscript
var gen := MDSAreaGenerator.new()
gen.shape = MDSAreaGenerator.Shape.HYBRID
gen.curves = 0.5                 # rounded corners
gen.slants = 0.3                 # corners cut on a slant
gen.room_min = Vector2i(2, 2)
gen.room_max = Vector2i(5, 3)
gen.seed_value = 7
var r := gen.generate(world, Rect2i(0, 0, 24, 14), 0, "The Ashen Depths")   # box in paint cells
print(r.rooms.size(), " rooms, ", r.doors, " doors")
MDSAreaTools.link_touching(world, r.rooms, 0)     # doors to the areas it touches
gen.fill(world, painted_cells, 0, "The Ashen Depths")   # cells you painted become rooms too
```

### Procedural dungeons (Flowing, Interlocked, Screens and Hybrid styles)

The area generator above cuts a shape into rooms and joins them at random. The **procedural dungeon generator** (`MDSDungeonGenerator`) makes an area that plays like a metroidvania: a route split by locks, what opens each lock placed so the area can always be finished, saves, loops, shortcuts and a boss.

**From the panel:** press **Dungeon...** (in Map tools, or on the Areas tab beside Generate...). Pick the style (Flowing, Interlocked, Screens or Hybrid), the area's name and color (it starts on a color far from your other areas), the number of rooms (0 for the style's range), the seed, and which abilities are found in the area and which the player already has. The dialog shows the plan as you change it (rooms, locks in order, loops, saves, a boss) and whether it can be finished, and, in two tabs, a preview of the rooms it will lay out (the start, saves, the boss and reward rooms colored, plain rooms in the area's color, locked and one-way doors marked) and the plan's graph (its places from the start on the left outward, links that need a lock in orange and named by what opens them, one-way links in pink with an arrow, optional places hollow). The preview is the same layout Generate makes; big layouts take a moment, so it is drawn on a worker thread. Generate stays off when the plan can't be finished or no layout fits. The new area goes in the first free space beside the map, on the layer you're viewing, and one Ctrl+Z takes it back. It isn't joined to your existing rooms by a door yet; add one with the Gate tool. The older Generate... tool, which cuts a shape into rooms at random, is still there.

It works in three steps:

1. **A plan** (`MDSProgressionGenerator` writes an `MDSProgressionGraph`). Places and how they join, before there are rooms: the main route with its locks (an ability, a key or a lever), saves, parallel routes, loops (some only open with an ability found later, to come back for), side branches ending in reward spots, one-way shortcuts back to saves, and an escape run when the style has one. What opens each lock goes in a reward spot by an *assumed fill*: each item goes somewhere reachable while the items not yet placed are assumed held, so the plan can always be finished. The plan is then played round by round to check it.
2. **The rooms.** An outline is cut into candidate rooms, more than the plan needs, and each place of the plan is laid on a room touching the rooms it joins. Rooms the plan doesn't use are left out, so the plan carves the area. A loop whose two ends don't touch gets a short corridor of free rooms; shortcuts open where a deep room happens to touch an earlier one. The laid-out area is played again and kept only if it can be finished.
3. **The world.** The rooms are written as one undo step: types (save, hub, boss, treasure), grants (`dash`, `item:<area>_key_1`, `flag:<area>_lever_1`), doors with their requirements on both sides, one-way gates for shortcuts and the escape run, and a `gen` value on each room naming its place in the plan. The area keeps its seed, style and plan in its own `gen` value. A world with no start room gets the area's.

**Styles** (`MDSStyleProfile`, a Resource you can save and tweak):

| | `MDSStyleProfile.flowing()` | `MDSStyleProfile.interlocked()` |
|---|---|---|
| Rooms | 8 to 12 | 20 to 40 |
| Room size | 2 to 3 screens across, 1 to 2 down | 1 to 2 screens across, 1 down |
| Loops, routes | 1 to 2 loops, one route | 4 to 8 loops, three routes |
| Locks | 2, mostly abilities | 4, a share are keys and levers |
| Keys from locks | close by | close early, farther later |
| Saves | before every lock and the boss | every few rooms, close before the boss |
| Shortcuts | 0 to 1 | 2 to 4 |
| Ending | boss, then a two-room escape run | boss |

Flowing suits fast, momentum-driven movement through a few big rooms; Interlocked suits dense maps you criss-cross and come back to.

A third style, `MDSStyleProfile.screens()` (**Screens** in the dialogs), plays like Interlocked (12 to 20 rooms, loops, keys and levers) but builds rooms the way hand-made platformer rooms are: each room is a rectangle of whole screens (the world's default room size), 1 to 3 across and 1 to 3 down, with no L shapes or steps, and doors where the screen grid puts them (side doors three quarters of the way down a screen, on its edge; floor and ceiling doors halfway along), so neighbouring rooms line up at their openings. Its room scenes are painted in the `screens` cave style (`MDSScreenRooms`): walls and a ceiling all round, the cave filling the room edge to edge, a floor along the bottom screens that rises and falls a jump at a time with now and then a hill in steps, rock hanging from the ceiling, jutting from the walls and floating in the middle, and, in a room more than one screen tall, shelves off the walls at each upper screen's floor with planks across the gap between them. Doorways, ledges and planks join the doors as in any other style, and the room check runs on each room.

With **Create room scenes**, a Screens area's rooms are cut as passages through solid rock, as on a hand-drawn map (`MDSStyleProfile.passages`, `MDSScreenRooms.passage()`), one screen or several: each screen row is open from wall to wall, its ceiling a few tiles under the screen's top, with a shaft up to each ceiling door and down to each floor door, and a shaft joining the floors, opening three tiles wide between two lips of floor. The way up to a ceiling door or to the floor above is a straight shaft between two bare walls, with no slanting steps: the player drops down it and climbs back up its walls with wall jump (planks up it only where two side doors leave no room for its walls). A long stretch of floor is left plain, made a hall, given a step of rock to hop, or made higher at one end with a block hanging after it, so no two rooms come out the same. What each room's doors need shapes it, whether the ability is found in this area or an earlier one:

- **Dash**: a pit of spikes past the doorway, too wide to jump; falling in puts the player back on safe ground.
- **Wall jump**: the shaft up to a ceiling door is narrow and left bare, rock on each side of it and nothing in it, climbed up its walls.
- **Double jump**: a wall before a side door higher than one jump; rock steps up to a ceiling door too far apart for one jump.
- **Grapple**: a higher wall before a side door with a ring over it (`MDSGrapplePoint`); rings up a bare ceiling shaft.

Every room of the area, its boss arena too, is drawn in two flat colors, one behind the passages and one for the rock with a tile of edge, and no plants (`passage_back`, `passage_rock`). The boss arena gets no tiers of platforms: only the ledges up to a ceiling door, and a plank across a floor doorway (`MDSOpenLayouts.arena(..., tiers)`). Pick them in the Dungeon dialog (**Rock, space**) or, per area, in the World dialog.

A fourth style, `MDSStyleProfile.hybrid()` (**Hybrid** in the dialogs), lays out its rooms as Screens does but builds each one the way Dead Cells mixes hand-made pieces with a generator (`MDSHybridRooms`, cave style `hybrid`): the room is walled all round and filled edge to edge, with a corridor along the ceiling and a hall along each screen's floor, and the rock between them cut into bands of solid blocks with halls between the bands, so the player walks above and below the blocks. How many blocks, how wide each is and where the shafts fall change with the seed, from band to band and from room to room, so blocks come out mostly rectangular but of uneven size, with now and then a step cut into a corner or a tall block reaching through two bands. The blocks at each end of a band reach the walls and the shafts between blocks are narrow (3 or 4 tiles), so the room is mostly rock. A ceiling door always gets a shaft under it, every band has a shaft for each screen, and no gap is left too narrow to fall into. The player goes over, under and between the blocks: along the halls, and up the bare shafts with cling grip (`cling_grip`), with no planks or ledges in them. A Hybrid area generated on its own hands out cling grip in its first room; in the World dialog, when the player hasn't cling grip yet, a **starter area** goes before the Hybrid area: a few one-screen rooms in a row, walked and jumped through with no planks, that hand it out, and the door into the Hybrid area needs it (`MDSStyleProfile.hybrid_starter()`).

With the Sunken Gardens pack in the project, Hybrid areas paint with its tiles by default (`asset_packs/sunken_gardens/sunken_gardens_tileset.tres`): each room in Garden limestone or Garden ruin (rooms joined by a door get different ones), a share of the blocks in Garden ruin, the walls, ceiling and floor in Deep ground, and the darker Garden wall behind the rock (`MDSStyleProfile.back`), with grass on the blocks and ivy under them. Pick other tiles with the area's **Tiles** button. Without the pack, Hybrid rooms use the world's tiles as before.

**Tiles for each area** (`MDSRoomLooks`, the **Tiles** button on each area's row of the World dialog and in the Dungeon dialog): pick the tileset the area's new room scenes paint with, the looks a room is picked from (terrains of that tileset, each ticked with how often it comes up, x1 to x5), an accent painted on a share of each room's blocks and a frame for every room's walls, ceiling and floor. Each room gets one look, picked by the seed; rooms joined by a door get different looks where the area has more than one. A room value `look` (the look's number, from 0) picks one by hand. The choices are kept on the area's profile (`MDSStyleProfile.room_tileset`, `looks`, `accent`, `accent_share`, `frame`, `solid_tiles`) and saved with it. **Collision: Solid** (on by default) makes the area's room tiles collide: tiles of its looks, accent and frame that have no collision shape in the tileset get a full-tile one. Off, collision is as the tileset has it. The tileset is used for new room scenes, and for scenes that have no tileset yet; an area with looks paints its rooms in them instead of the Room view's terrain fill.

Change any field, or start from `MDSStyleProfile.new()`. The older names `MDSStyleProfile.ori()` and `.silksong()` (and `preset("ori")`, `preset("silksong")`) still work and make the same two styles.

```gdscript
var gen := MDSDungeonGenerator.new()
gen.profile = MDSStyleProfile.interlocked()
gen.abilities = ["dash", "wall_jump", "double_jump"]   # handed out in this order
gen.held = []                                         # abilities the player already has (the game's start abilities when the area holds the start room)
gen.seed_value = 12
gen.room_count = 25                                   # or 0 for the style's range
var report := gen.generate(world, "The Weavers' Hollow", Vector2i(0, 0))   # top-left paint cell
print(report.ok, " ", report.rooms.size(), " rooms ", report.issues)

# Or plan first, change the plan, then lay it out.
var planner := MDSProgressionGenerator.new()
planner.profile = MDSStyleProfile.flowing()
planner.seed_value = 3
var plan := planner.generate()
print(plan.check().ok, " ", plan.loop_count(), " loops")
gen.layout(world, plan, "The Spirit Grove", Vector2i(60, 0))
```

The report lists any plan edge it couldn't hold (`dropped`, with a sentence each in `issues`): a loop is dropped only when no corridor reaches round, and the area can still be finished without it. The same seed makes the same area.

**Can a player get through? (`MDSTraversal`).** It turns the Gameplay Kit's movement numbers into tiles (jump height v²/2g, jump length, dash length, a second jump, wall jumps, grapple reach, gliding) and works out, for each pair of a room's gates, the smallest ability sets that get a player from one to the other (`signature()`, using `MDSRoomPainter.climb_reach`). `store()` keeps it in the room's `traverse` value. `MDSTraversal.check_world(world)` then holds every door's ability requirements against those signatures: a door that needs dash where both its rooms can be crossed without dash is **too easy**, one that nothing gets to is **blocked**. Rooms without a signature are left out.

```gdscript
var t := MDSTraversal.from_config(load("res://my_movement.tres"), 32.0)   # an MDSMovementConfig
var open := MDSTraversal.open_cells(terrain_layer, Rect2i(0, 0, 36, 20))
t.store(world, "Ashen_Depths_03", open)
for issue in MDSTraversal.check_world(world):
	print(issue.room, " ", issue.gate, " ", issue.problem, " ", issue.requires)
```

**Room scenes for the generated rooms.** Tick **Create room scenes** in the Dungeon dialog and, once the map rooms are written, each room gets a scene in the scene folder, a cave painted through it in the style of its place in the plan (`profile.cave_fills(kind)`: `outdoor` and `linear` for Flowing, `cave`, `rooms` and `arena` for Interlocked, on top of the Room view's fills), and the objects the plan calls for:

- a save room gets an `MDSBench`;
- an ability it hands out gets an `MDSAbilityPickup` (the ability's resource from `gameplay/data/`), a key an `MDSPickup` of a key item, a lever an `MDSSwitch` setting its flag;
- the boss room gets an `MDSBossArena` across its floor with an `MDSBoss` in it;
- a door with requirements gets an `MDSGateBarrier` just inside it, under its `MDSGate`, which opens when the requirement is met.

Objects stand on floors the player reaches from the doors and gets back from (the room check's reachability), away from the doors and from each other. Then every room is checked as the Issues tab's Geometry check does it, with the game's own player (`MDSRoomCheck.player_from_movement()`, unless the world's `player` setting says otherwise) and the route check on (`check_routes`): from each door the player must reach every other door, walking, jumping, dropping off edges and down through one-way floors, and get back out from every floor it can drop onto. Caves are painted to pass it: steps no higher than a jump, ledges up out of deep drops, room to pass under low rock, and one-way planks in narrow climbing shafts. Thin floating rock in the player's way becomes one-way planks they jump up through, planks no one can reach from the doors are left out, and planks up a shaft sit on alternate sides, a zigzag rather than a ladder. A room that still fails is painted again with wider passages and with ledges where the player got stuck, and the best try is kept. The status bar names any room left with a problem. The map rooms can be taken back with Ctrl+Z; the scenes stay. Objects it placed are marked (`mds_generated_object` metadata), so building again replaces them and keeps what you added by hand. In code:

```gdscript
var report := gen.generate(world, "The Spirit Grove")
var ids: Array[String] = []
ids.assign(report.rooms)
var built := MDSGeneratedScenes.build(world, ids, func(id: String) -> String: return "res://rooms/%s.tscn" % id)
print(built.placed, built.issues)   # room -> [{kind, name, pos}], room -> [{kind, message, pos}]
```

The room check (here and in the Issues tab) treats an `MDSGateBarrier` as open: it asks whether the way through is there once the door opens.

**Several areas at once.** **World...** (beside **Dungeon...** in Map tools and the Areas tab) generates a whole world of 2 to 6 connected areas, each a dungeon of the style you pick for it, as one undo step (`MDSWorldGenerator`):

- the abilities ticked as handed out are shared out between the areas in order, earlier areas first (with more areas than abilities, the last areas lock their doors with keys and levers only);
- each area after the first opens off an earlier one, and the door into it needs the last ability the area before it hands out, so the areas are played in order with backtracking between them;
- each area is planned knowing the abilities the player has when they arrive, and laid out beside the area it opens off with its start room touching it, so the door between them leads into its start;
- the whole world is then played from the first area's start as the Progress tab does it, and kept only when every room is reached.

The dialog shows which area hands out what and which door opens each area, and, as the Dungeon dialog does, a preview of the world it will make: a **Rooms** tab with each area's rooms in its colour and a **Plan graph** tab, for the whole world or the area picked in **Show**. Click a room on either to select it: the line under the preview names its area, its place in the plan, what it hands out and what its doors need (`MDSWorldGenerator.preview()` gives the same layout in code). **Create room scenes** works here too, each room's cave in its own area's style. Each area's row has its map color (it starts on a color far from your other areas and from the areas above it) and, for a Screens area, the colors of its rock and of its open space (`gen.colors`, `gen.rock_colors`, `gen.back_colors`).

The layout is made on a worker thread while you change the settings, and **Generate** writes that same layout at once (`MDSWorldGenerator.apply_preview()`); if you change something just before, it waits for the new layout and then writes it. **Create room scenes** then builds one room at a time with a count in the status bar, so the editor stays usable while a big world is built.

```gdscript
var gen := MDSWorldGenerator.new()
gen.area_count = 3
gen.styles = ["flowing", "interlocked", "flowing"]
gen.seed_value = 7
var report := gen.generate(world, Vector2i(0, 0))
for area in report.areas:
	print(area.name, " hands out ", area.found, ", entered from ", area.parent, " ", area.entry)
```

### Importing a map image

**World > Import map image...** turns a picture of a map into rooms on the map: a PNG exported from MDS or MetSys, a map made in another tool or drawn in a paint program, a screenshot of a game's map. You can also drop the picture on the map (from the FileSystem dock, or from outside Godot), or right-click empty space > **Import map image here...**.

- **The grid** is found from where the rooms' edges are, across and down on their own, since cells are often wider than tall. The picture's cells become paint cells. When several sizes fit as well, the one shaped like the world's paint cell wins. You can also set the cell size and where a cell starts by hand. A PNG that MDS exported has a sidecar file (`<picture>.mdsmap.json`) that gives the grid exactly, and **Place: Where they were** puts its rooms back on the same paint cells.
- **Areas:** room colors become areas, grouped by hue and saturation, so the shades one map style draws a room in are one area. Name them in the dialog; an existing area's name puts the rooms in it.
- **Rooms:** cells of one area with no wall line between them are one room. A wall line is ink (dark lines) or any line unlike both rooms' colors, the lines MDS's map styles draw. Other choices are one room per color region, or one per cell.
- **Doors:** a gap in a wall, or a gate marker on it (the squares MDS draws), is a door: a pair of connected gates. Rooms no door reaches get a door to a room they touch.
- **Paint cells per cell** makes each cell of the picture several paint cells. A MetSys map's cell is a whole screen: 4 x 4 by default.
- **A map drawn with no grid** (a Hollow Knight or Silksong map: each area one shape, filled with a dark color and outlined in a lighter one, areas touching, names written beside them) is read as shapes when no grid is found, or with **Rooms: Drawn map: a shape per area**:
  - Each flat fill is found, with its outline, blends and the icons drawn on it. Fills that touch and are nearly the same color are one area, so two areas a shade apart stay two. Names written on the background are left out.
  - Each area lies on the paint cells it covers (**Drawn map: cells across** sets the scale, 120 by default), thin corridors kept. It is split into rooms like a generated area (rectangles, L and T shapes, shafts), with doors between them. Each room keeps the part of the area's outline it holds, so curves and slants show on the map.
  - Two areas that touch get a door between them. A part of the map apart from the rest (a gap in the drawing) gets a short passage to the nearest room, so every room can be walked to.
  - Areas are named "Imported N" (the picture's writing isn't read): name them in the dialog. Code: `MDSMapShapes`, `MDSMapImageImporter.RoomMode.SHAPES`, `shape_cells_across`.
- The preview shows the grid, the rooms in their area colors and the doors. Cells other rooms already have are left out, and one undo takes the import back.

```gdscript
var imp := MDSMapImageImporter.new()
imp.load_image("res://maps/castle.png")   # reads <picture>.mdsmap.json too, if there is one
var found := imp.analyze()                 # {cell_size, grid_offset, cells, areas, rooms, doors, warnings}
world.checkpoint()
var made := imp.apply(world, 0)            # right of the rooms on layer 0
print(made.rooms.size(), " rooms, ", made.doors, " doors")
```

### Merging rooms

Several rooms of the map can become one. Select them first: Ctrl+click rooms, or Ctrl+drag a box on empty space. Then press **Merge rooms** (tool panel's Tools section) or Ctrl+M, or right-click one of them > **Merge the N rooms into one...**. For a whole area, right-click one of its rooms > **Merge area X's rooms into one...**.

- **One room selected** merges with the rooms it touches: those of its area when it has one and touches any of them, else all of them (right-click > **Merge with the rooms it touches...**).
- The rooms must be side by side: a room that touches none of the others selected is named in the status bar, and nothing is merged. Rooms meeting only at a corner don't touch.

- **Keep** picks the room that stays. It keeps its id, its scene and its settings; names, notes and abilities it lacks come from the others.
- The others' rectangles and curved outlines join it, and so do their gates to the rest of the map. A gate whose name is taken is renamed, side plus number. Gates, links (their gate ends too), the start room and objectives that named the merged rooms now name it.
- The gates between the merged rooms go. Where they were, the merged room keeps doors between its parts (`part_doors`), and it keeps its old rooms as `parts`.
- **Bring what is painted in their scenes into its scene** copies the other rooms' content into the kept scene, where it was on the map. That covers tiles (only those inside their own room, with the walls where they meet drawn as one again), freeform shapes, stamps, effects, pictures and other nodes (enemies, pickups, instanced scenes). Tiles of another tileset, or off the grid, come as free tile pieces. Gate nodes and map guides are made anew. Their old scenes stay on disk, no longer used.
- **Generate a cave for the merged room** builds it from its shape on the map, with the Room view's fills and Generate options. **Walls where the old rooms met** keeps a wall between its parts, with openings at their old doors and each part reached through them. Off, it is one open cave. **Variation** gives another cave.
- **Open it in the Room view** goes on there. Generate cave and New variation work on it too; the **Merged walls** option is the same choice.
- Ctrl+Z on the map takes the merge back. Scene files changed by the options stay as they are.

```gdscript
world.checkpoint()
var r := world.merge_rooms(["Hall_01", "Hall_02", "Hall_03"], "Hall_01")
# r: {id, removed, renamed: {"Hall_02/left1": "left2"}, dropped, sources}
MDSWorldSceneTools.combine_room_scenes(world, r.id, r.sources, tiles)   # their scenes' content
MDSWorldSceneTools.prepare_merged_scene(world, r.id, ["right1"])         # gate nodes, map guides
painter.generate_cave(world, r.id, 7, 0, 0, {}, {"parts": true})         # walls between its parts
```

### Full view: every room at its real size

The tool panel's View section has three views: **Map view** (the world map), **Full view** and **Room view**. The **Full view** shows every room of the map's layer where it is on the map, at its real size, with what its scene holds: each room's outline in its area's color, its name, its gates, and the area names. It works on an empty world too: draw the rooms there first, then generate the map from them. Right-click a room on the map > **Show in the Full view** opens it there.

![Full view: outlines drawn, then rooms with their caves](docs/full_view.png)

- **Drawing rooms:** the Full view section's tools draw outlines at the rooms' real size.
  - **Rectangle**: drag a box. **Ellipse**: drag its box (Shift: a circle). With **Snap to cells** they sit on the paint cells' corners.
  - **Polygon**: click its corners, then click the first one, double-click or press Enter. Backspace takes the last corner back, Esc drops it. Corners snap to the world grid.
  - **Curvy**: drag around it freehand and release. It closes and is smoothed.
  - An outline shows the paint cells it will take. Cells other rooms have are left out.
- **What an outline makes** (**Make**): **One room each**, or **Split into rooms** like a generated area (rectangles, L, T and U shapes, shafts, up to the size set beside it) with doors between them. **Area**: a new one (outlines that touch share it), none, or one of the world's. Changing them changes the outlines selected too. Outlines of the same kind and area that overlap are one.
- **Generate map** makes the outlines selected, or every outline, rooms on the map. Their rectangles are the paint cells the outline covers, and the outline is the rooms' outline on the map, so curves and slants show. Each outline gets a door to every room or area it touches. **Caves too** also makes a scene for each new room and a cave in it. **At once** makes every outline rooms as soon as it is drawn. One Ctrl+Z takes it back to the outlines.
- **Rooms tool:** click rooms and outlines to select them (Ctrl or Shift adds or takes out), or drag a box on empty space. Drag them to move them: rooms follow the mouse a world-grid step (a tile) at a time, their top-left corner on the grid, so their tiles line up with the rooms around them (with **Snap to cells** off, to the pixel); they stop flush against other rooms and slide along them, and get doors where they touch. Delete removes them, Ctrl+A selects everything, the arrows nudge, Ctrl+Z / Ctrl+Y undo and redo on the map. One room selected shows in the Inspect tab.
- **Room view of the rooms selected:** double-click one of them, press **Edit selected**, or press **Room view**.
- **Generate area** drags a box for the Generate area dialog, as the map's tool does.
- **Tile palette and fills:** before any room is edited, the tile palette shows the rooms' tileset (the world's `room_tileset`) with its sheets, and the Fill list its terrains and kinds. Tiles picked there become the Terrain brush's fill, ready for the press in a room.
- **Painting:** pick a Room painting tool and press in any room. It is edited from then on (a room without a scene gets one), as with [several rooms in the Room view](#room-view-painting-the-room-itself): each keeps its changes and undo, painting stops where another room starts, **Save** saves them all, and **Generate all** / **New variation for all** make caves in the rooms selected, or all of them. **Generate cave** and **New variation** work on the rooms selected too.
- **Crossed and backtracked:** before making caves, Generate all joins the rooms no door leads to: a door where they touch (areas side by side), a passage through the free cells where they don't (a new room, `Passage_01`). One Ctrl+Z on the map takes them back. Every room's gates then reach each other both ways, doors in floors and ceilings included (see **Paths** below).
- **Scenes** dragged from the FileSystem dock or the Scenes tab show where they will go: the shape of their room (their MapBounds, else the paint cells their terrain covers and closes in, so an L stays an L, else what their pictures cover), centred on the mouse. It follows the mouse a grid step at a time, its corner on the world grid so its tiles line up with its neighbours' (to the pixel with Snap to cells off). Over rooms the shape stays flush against them, sliding along them, never over one; within a third of a paint cell of one it goes against it. Dropped, it is a room there, its gates connected to those facing them in the rooms it touches. Dropped on a room without a scene, a scene becomes that room's.
- **2.5D preview** (Room painting section) shows every room in the view.
- **Big worlds open at once.** The Full view never loads every room's scene. Zoomed out (below 35%, as far as the pictures are as sharp as the scenes), each room shows its picture, or its outline until the picture is there. Pictures come from the cache the World map and `MDSRoomPictures` share: read from disk off the main thread, or drawn in the background two rooms at a time the first time. Zoomed in, the scenes of the rooms in view and a little around it come in a few a frame, nearest the middle first, at most 40 at once. Rooms the view leaves let go of their scenes. A room being edited always shows its tiles. Weather and backgrounds are left out here; the Room view shows them.

```gdscript
world.checkpoint()
MDSRoomSketches.add(world, 0, MDSRoomSketches.ellipse(Vector2.ZERO, Vector2(1440, 810)), MDSRoomSketches.ROOMS, MDSRoomSketches.NEW_AREA)
MDSRoomSketches.add(world, 0, MDSRoomSketches.freehand(stroke_points))      # one room, curvy
var made := MDSRoomSketches.new().generate(world, 0)   # {rooms, areas, doors, outlines, left}
room_view.open_full(world, 0)                          # the Full view of layer 0
```

The outlines are kept in the world file (`"sketches"`) until they are rooms.

### Room view: painting the room itself

The map is one view of a room; the **Room view** is the other. It shows the room at its real size and lets you paint what's inside it. Open it with **Room view** in the tool panel's View section, **Paint room** in the Inspector, or right-click > **Paint room (actual view)**. A room that has no scene yet gets one first. From the Full view, **Room view** opens the rooms selected there.

**Several rooms together:** with an area selected, or several rooms selected on the map (Ctrl+click, Ctrl+drag a box) or in the Full view, **Room view** shows them all where they are on the map. You can also right-click > **Edit area X in the Room view** or **Edit the N rooms in the Room view**. One room is edited, and the others show around it, dimmed, with their names.

- A click in another room edits that one, and the press goes on there: a brush stroke paints in it at once.
- Each room keeps its changes and its own undo while you edit another. Painting stops where another room starts.
- **Save** saves every room changed. **<** and **>** go to the previous and next room.
- **Generate all** makes a cave in every room shown, joined at their doors. **New variation for all** makes other caves. Ctrl+Z undoes them room by room.
- Changes made in the editor to any of their scenes show too. In code: `MDSRoomView.open_rooms()`, `activate_room()` and `generate_all()`.

![Map view and Room view](docs/map_and_room_view.png)

- **Layers:** the list at the top of the controls shows or hides each layer of the room, farthest first: **Parallax background**, **Background effects**, **Background**, **Stamps (back)**, **Animated (background)**, **Terrain**, **Decor**, **Stamps**, **Foreground**, **Stamps (foreground)**, **Animated (foreground)**, **Foreground effects**, **Parallax foreground**, **Objects** (the scene's other nodes) and **Guides** (grid, outlines, gate boxes, reachability). **All** and **None** set them all.
  - **Solo** shows one layer alone and points the tools at it (that layer's brush, the Stamps or Effects tool at that depth); click it again for the layers as they were.
  - Hidden things can't be picked, and nothing is saved hidden. The list is remembered per project. In code: `MDSRoomView.set_layer_visible()`, `set_solo()` and `MDSRoomCanvas.set_layers()`.
  - **Save writes only the ticked layers.** The room scene gets only the layers ticked, so the game, Play from here and Godot's 2D editor show only those. The unticked layers are left out of the scene and kept beside it in `<room>.mds_hidden.tres`; the Room view puts them back when it opens the room, even after Godot restarts, and a Save with them ticked writes them into the scene and deletes that file. Objects are always saved. Unticked **Background effects**, **Foreground effects**, **Parallax background** or **Parallax foreground** also turn the room's weather (effects of that depth), parallax and animated background off in the world for this room; the Room view still previews them, and ticking them and saving again brings the room's own values back (kept in the room's `layers_off` value). In code: `MDSRoomPainter.save_layers(skip)` and `MDSRoomLayers.apply_to_world(world, id, skip)`.
- **Brushes:**
  - **Terrain** paints ground and walls on the `Terrain` layer.
  - **Background** paints behind the room.
  - **Decor** places grass, ferns, flowers, mushrooms, vines, stalactites or hanging moss.
  - **Erase** removes the top tile under the brush: a stamp or free tiles, else the decoration, else the terrain, else the background, including palette tiles and solid colors. One stroke peels one layer per cell. The list next to the tools can limit it to **Decor only**, **Terrain only** or **Background only**, or clear **All layers**. Shift+Erase removes background only.
  - `[` and `]` change the brush size; the wheel zooms and middle/right drag pans. **Undo**/**Redo** (Ctrl+Z / Ctrl+Y) step through strokes and shapes.
- **Fill:** the list below the tools (Room painting section) sets what the current brush paints:
  - a **terrain**, autotiled with Godot's terrain system;
  - **random tiles of a kind** (foliage, grass, vines...);
  - the **palette tiles** you picked;
  - a **solid color**, for example a sky or cave backdrop for the background.

  Each brush remembers its own fill.
- **Shapes:** instead of **Brush**, choose a shape and drag a box in the view. Releasing paints it; Esc cancels. Shapes work with every brush, including Erase, which carves curved caves.
  - **Rectangle** fills the box.
  - **Irregular** fills it with an organic rock blob.
  - **Left**, **Right**, **Top** and **Bottom curved** make a mass whose named side follows a curve. The opposite side is the flat base:
    - Top curved is ground: hills, bowls, ramps.
    - Bottom curved hangs from the ceiling: arches, overhangs.
    - Left curved grows out of a wall on the right; Right curved grows out of a wall on the left.
  - **Curve** sets the curve:
    - convex (dome) and concave (bowl);
    - slope, rounded corner, quarter-pipe and S-curve ramps;
    - hill, mesa, rolling hills, steps and spikes.
  - **Flip** mirrors ramps. **x** sets the number of waves, steps or spikes.
  - **Irregular %** roughens any shape's edge into natural-looking rock.

![Curves: top, bottom and irregular left curved](docs/room_shapes_curves.png)

- **Tile palette** (the **Tiles** tab on the right, also opened with **Tile palette** in the tool panel) shows the room tileset's spritesheets.
  - **+ Sheet** adds a PNG, WebP or JPG. Set the tile size, margin and separation, and whether the tiles are solid. Sheets drawn at another size than the room grid (16 px art on a 32 px grid, say) are scaled to fit it, and empty cells are skipped.
  - Drag over tiles to pick one or a block. The current brush then paints them as a repeating pattern, or picks random tiles from the block when **Random** is on.
  - **Turn** turns the picked tiles clockwise, anywhere from 0 to 360 degrees (**-90°** / **+90°** for quarter turns), and **Mirror** flips them left to right. The preview next to it shows them as they will be placed. The **Place** tool puts them in the room at exactly that angle. The brushes paint them on the grid, turned to the nearest right angle: the block's pattern turns with them, and so do their collision shapes.
  - **Make terrain** turns a picked 3x3 box (corners, edges, fill: the usual platformer layout) into an autotiling solid terrain. It also accepts a 4x4 block ordered by connected sides (1 right + 2 bottom + 4 left + 8 top). For a 3x3 box, the pieces it lacks (1-tile columns, ledges, single blocks) reuse the closest tile. The terrain then appears in the fill list, and Generate cave can use it.
  - **Solid on/off** adds or removes full-tile collision.
  - **Tag** gives tiles a kind (`grass`, `flower`, `foliage`, `vine_top`...), so kind fills, Auto-decorate and Generate cave use your art.
  - Colored marks on tiles show which are solid (red), tagged (blue) or part of a terrain (bar).

![Room painted with shapes, a spritesheet terrain, palette bricks and a color background](docs/room_shapes.png)
- **Place** puts the tiles picked in the palette anywhere in the room, off the grid, at the palette's angle. Click to place them, and drag right away to move them; **R** / **Shift+R** turn the next ones by the **Turn** step (15° by default). **Shift+click** removes free tiles. The tiles placed stay selected: drag their handles to resize them.
  - The **Layer** list sets their depth: Background, Terrain, Decor or Foreground. Free tiles draw and collide like that layer's tiles, so solid tiles stay solid at any angle, and Check room collides with them where they are.
  - **Snap to tiles** puts their corner on the grid; at a right angle they then line up with the grid's tiles.
  - Free tiles are kept as small `TileMapLayer`s, each with a position and an angle, in the scene's `Tiles` node (`mds_tiles` metadata: their layer). They need nothing from the addon at runtime.
- **Select** picks things in the room and moves them, as freely as rooms and areas on the map.
  - Click a tile on the grid, free tiles, a stamp, a picture or a freeform shape to select it. **Shift** or **Ctrl** + click adds it to the selection or takes it out. Drag a box to select everything in it. The **Layer** list limits what is picked: everything, one layer's tiles (on the grid and free), or items only.
  - Drag the selection to move it **by pixels**. Grid tiles moved off the grid become free tiles. With **Snap to tiles**, it moves **by whole tiles**, and grid tiles stay on the grid.
  - **R** / **Shift+R** (or the **+** and **-** buttons) turn the selection around its middle. The arrows nudge it a pixel; with Shift (or Snap to tiles), a tile. **Delete** removes it and **Esc** clears it.
  - Turning grid tiles a quarter turn with Snap to tiles keeps them on the grid, each tile turned. Turning freeform shapes turns their points, so moss still grows on their new tops.
  - **To grid** puts selected free tiles back on their layer's grid, at the nearest right angle.
  - Every move, turn, resize and delete is one undo step.
- **Resizing:** what is selected has eight handles, on its corners and the middles of its sides: left, top, right, bottom, and the four corners. So do what the Place and Stamps tools placed last, the Freeform tool's shape and the selected effect.
  - Drag a handle to resize: its sides follow the mouse and the opposite ones stay. **Shift** on a corner keeps the shape. With **Snap to tiles**, the sides go to the tile grid. The cursor shows which way a handle resizes.
  - Stamps, pictures and free tiles scale. Freeform shapes scale their points, so their edges stay sharp and their moss grows on their new tops. Grid tiles become free tiles, scaled.
  - Effects get a new area. One that stands on its position, like a steam vent, keeps its feet where they are when its top is dragged.
  - In code: `MDSRoomCanvas.resize_selection(box)` and `resize_effect(effect, area)`.

![Palette tiles placed at angles, a ledge selected and moved off the grid, ruins traced as they are drawn](docs/place_and_select.png)
- **Generate cave** builds a starting room from the room's shape on the map. It places rough cave walls, a floor and ledges jutting from the walls, and keeps openings wherever the room has gates. Then it adds the layers with what you picked for them:
  - **Terrain:** the Terrain fill, autotiled or not. With palette tiles or a solid color it works even when the tileset has no terrains.
  - **Background:** the Background fill, behind the cave only.
  - **Decor:** decorations on floors and under ceilings, most floor ones of the Decor fill.
  - **Foreground:** the Foreground fill in front. A solid color or a terrain fills the rock deep in the walls (the dark mass of a Hollow Knight room). Tiles hang from ceilings and tuft the floors' edges.
  - **Stamps:** stamps of the set and category picked for the Stamps tool, along the floors, as the tool places them: its **Size**, and its **Random** (off: only the one sprite picked there, exactly at the Size). A new variation replaces the ones it scattered.
  - **Paths:** every gate reaches every other one *and back*: walking, jumping and falling, checked with `MDSRoomPainter.climb_reach()`. Where the cave doesn't allow it, a path is carved through the room's own cells: tunnels as tall as the player, and shafts with ledges on alternate sides to climb. A floor goes under a tunnel only where a drop is too deep to climb out of. A door in the floor or the ceiling has ledges up its doorway on alternate sides, on rows of the world's grid, so the room above's and the room below's make one climb, and a player who drops in through a ceiling gate can climb back out. A room whose outline comes apart is joined through its rectangles, and one too narrow for a path is generated again, wider. Jump height and player size come from **World settings > Player**.
  - **Cave shape** (under the options): **Natural** grows the cave from the room's outline. A shape carves the cave's open space as that shape instead: **T**, **U**, **H**, **L**, **i** (a shaft with a chamber over it, joined by a narrow neck), **Cross**, **Ring**, **S** (switchbacks), **Freeform** (a winding cave with chambers), **Mixed** (any shape, at random for each), or **Several picked**: tick the shapes in the list under it, and they are shared out among the room's shapes, each at least once when there are as many, in an order of their own each generation.
    - **Turn** them by any angle from 0° to 359°, clockwise: a T turned 90° opens to the left, a U turned 180° is a ∩, 45° slants them (made smaller to stay in the room). **Random turn** turns each shape its own way, a new one each variation (the stamps' **Random** is the Stamps tool's own).
    - **x** puts several in a room, side by side along its long side (a grid when many), joined by tunnels; **Wide** sets their passages' width in tiles (0: from the room's size, never lower than the player).
    - **Style**: **Cave** (nonlinear) gives them rough rock edges and ledges on alternate sides up their tall parts. **Linear** gives straight walls and flat floors, and leaves the shapes' tall parts as smooth walls the player climbs (the Gameplay Kit's wall jump or climb); the shafts carved across open space to join the gates keep their ledges, having no wall to climb. The gates are joined as for any cave, a wall climb counting in a linear room.
    - **Skeleton** (trunk and branches) isn't a letter: it builds the room from shafts crossing a few levels of passages, with chambers, halls, chimneys, loops and pillars, their widths swelling and pinching along them, so a seed changes the room's structure and not only its edges. **Profile** names a cave profile file (JSON, numbers only: the ranges a room should fall in for its open share, floor, ledges and passage thickness, and the passage widths to draw from; the MCP tool `mds_cave_profile` writes one from rooms you like and `mds_cave_stats` shows what a room measures). **Tries** makes up to that many rooms and keeps the first inside the profile's targets, **Variance** (0 to 1) sets how far its draws stray from the typical room. With no profile it draws from generic widths. In a merged room it leaves a wall where the old rooms met, as Natural does. **Wide** sets the shafts' width; **Style** Linear leaves no ledges (the shafts are climbed), Cave puts ledges up them. In code, the fills' `cave`: `{shape: "skeleton", profile, tries, variance, width, style}` (`MDSCaveSkeleton`, `MDSCaveProfile`, `MDSCaveStats`).
    - **Outdoor** and **Arena** aren't caves (no shape is picked, `MDSOpenLayouts`):
      - **Outdoor** is an open world's surface: open sky over rolling ground, slopes and the odd pit to jump, floating ledges a jump apart, and no ceiling. A room's sides are open where another room goes on beyond them and walled where none does (a cliff at the world's end). The hills follow the world's columns, one shape per area, so rooms side by side meet at the same height, and a room lower or higher than its neighbour eases its ground to meet it halfway at the shared edge. Side gates get the ground at their doorstep, a gate in the floor a hole through it. The Background fill makes a band of bushes along the ground and leaves the sky clear for the parallax and the backdrop. Pair it with **Open worlds** (`stream_rooms`, in [At runtime](#at-runtime-mdsworldgame-no-metsys-needed)).
      - **Arena** is a fight room: a flat floor three tiles thick, walls and a ceiling, and platforms in tiers a jump apart, the same on both sides, with a high one in the middle in a tall room.
    - **Rooms** isn't a cave either (no shape is picked, `MDSRectRooms`): straight-walled chambers. The room's box is split again and again (binary space partitioning; **Splits** sets how many times, 1 to 6, default 4) and each part gets one rectangular chamber. Chambers side by side are joined by flat corridors as tall as the player, with ledges where a corridor drops into a lower chamber; chambers one above the other are joined by shafts with ledges on alternate sides. Tall chambers get ledges in tiers a jump apart. Each gate is led to its nearest chamber. Every chamber and side gate is checked to reach every other one and back; a layout that doesn't is made again from the next seed (up to 12 times), and a chamber that still can't be reached is filled in. In an L-shaped or curved room, parts mostly outside its shape get no chamber. In code: `{style: "rooms", depth}`.
    - **Hazards** (any style; **None**, **Few**, **Some** or **Many**, and which **Kinds**): **Spikes** (a strip two tiles wide to jump over), **Spiked pits** (a hole two tiles deep dug into a floor, spikes at its bottom) and **Gauntlets** (a long floor spiked between stone pillars, crossed on their tops). They are placed after the paths are made. None goes on a doorstep, a ledge, or the end of a corridor or a shaft. Each one is checked, and taken back if it would stop a gate or a chamber reaching the others and back (standing on spikes doesn't count as ground). About 0.6, 1.2 or 2 per chamber (in other styles, per 240 open tiles). Each becomes an `MDSHazard` that puts the player back on safe ground, marked as generated: New variation replaces those and keeps hazards placed by hand. In code: `{hazards: "some", hazard_kinds: ["spikes", "pit", "gauntlet"]}` in the fills' `cave`, with any style (`MDSRoomHazards`; `MDSRoomPainter.hazards_placed` lists them). `MDSRoomPainter.climb_reach()` takes the spiked cells as `deadly`.
    - Generate cave, New variation, Generate all and New variation for all use it, in the Room view and the Full view, and so does Generate caves for an area (`MDSCaveShapes`; in code, the fills' `cave`: `{shape, shapes, rotation, count, width, style, depth, hazards, hazard_kinds}`).

  Untick any of them under the buttons. **New variation** rerolls it and **Auto-decorate** redoes only the decorations. Everything stays inside the room's shape, and irregular rooms get rock in their notches.
- **Gates follow the cave.** Generate cave and New variation move the room's gate nodes onto the doorways they carve. Each `MDSGate` goes to its opening's middle on the room's edge, its collision box across the opening: 128 px along it and 48 across, clear of rock. A side gate's box stands on the ground kept under it.
  - The Room view draws the gate nodes' boxes in yellow.
  - The move is part of the generation's undo step, and saving writes it.
  - A map gate with no gate node is named in the status line: **Inspect > Write to scene** adds it.
  - In code: `MDSRoomPainter.gate_openings`, `fit_gate_nodes()` and `gate_boxes()`.
- **A whole area:** with an area selected on the map (or a room of one open), the Room view shows the area's rooms in the order a player meets them: **<** and **>** go through them. **Caves for the area** generates a cave in every room with these fills and options. Rooms without a scene get one, and every room joins its gates both ways, so the whole area can be crossed and backtracked. **Leave rooms already painted alone** keeps the painted ones. The Areas tab (**Generate caves...**) and the map's right-click menu do it too. In code: `MDSWorldSceneTools.generate_area_caves(world, ids, path_for, fills)`.
- **Save** writes the tiles into the room scene's `Background`, `Terrain` and `Decor` TileMapLayers (creating the missing ones) and touches nothing else in the scene. A scene open in an editor tab is reloaded. The map's silhouette updates from the terrain, so the two views stay in sync. Leaving the Room view saves automatically.
- **Tiles:** with no tileset, MDS generates a starter pixel-art "mossy cave" set at `res://mds_tiles/mds_cave_tileset.tres`. It has moss-topped rock with collision and autotiling, a cave wall, teal foliage and decorations. Its atlas is the PNG next to it, `mds_cave_tileset.png`: repaint that and the tiles change.
  - Rooms that already have a TileSet keep it. Its terrains appear in the fill list, and tiles with an `mds_kind` custom data string (`grass`, `vine_top`, `stalactite_small`, `foliage`...) are used by the kind fills and Auto-decorate.
  - Sheets, terrains, tags and colors added from the palette are saved into that TileSet: its `.tres` file, or the scene when the TileSet is embedded in it.
  - Solid colors are one white tile tinted by alternative tiles.
  - **No images inside tilesets.** Godot writes an image embedded in a `.tres` out byte by byte: the starter atlas alone made 850 KiB of text. Sheets are linked PNG files and small images are packed (compressed without loss). A tileset made by an older version is mended when a room opens with it: its tiles stay the same and its file shrinks (916 KiB to 70 KiB for a starter tileset with a sheet added).
  - **Broken tiles:** when a sheet is removed, or its tile size is made bigger so fewer tiles fit, the tiles painted with the lost tiles draw nothing, and Godot logs "The TileSetAtlasSource atlas has no tile at ..." each time it loads the tileset. The Issues tab lists the rooms that have them, and **Remove broken tiles** (Room view, shown when the room has some) erases them and rewrites the tileset so it loads cleanly. Sheets scaled to the room grid are saved as `<sheet>_<tile size>_to_<grid>.png`, so adding a sheet again with another tile size never overwrites one a tileset already uses.
  - Change the default in **Scenes > World settings > Room tileset** (stored as `settings.room_tileset`), for example to the [Mossgrove asset pack](asset_packs/mossgrove/README.md)'s TileSet.

Only solid tiles (with collision) count as terrain for the map silhouette. Background and decoration layers never do.

#### Freeform terrain, stamps and the foreground

Tiles are great for straight platforms, but organic caves need smooth curves, rounded moss-covered ledges and layers of foliage. Three more tools paint those:

- **Freeform** draws terrain as a smooth curved shape instead of tiles.
  - **Draw** mode:
    - click points, then close the shape by clicking its first point, double-clicking or pressing Enter;
    - or drag freehand;
    - or pick a **Shape** (Irregular, curved sides...) and drag its box: the shape becomes a smooth freeform.
  - **Edit** mode:
    - drag a point to reshape; Alt+click removes one, and double-clicking an edge adds one;
    - drag inside a shape to move it; Delete removes it;
    - drag the handles on its sides and corners to resize it (see **Resizing** below).
  - **Style** (the fill list) sets the look: a repeating fill texture, textured strips along edges that face up (moss, grass, crystals) and down (dark rock with dripping roots), an outline, and clumps scattered along the edges.
  - **Layer:**
    - **Terrain (solid)** gets exact curved collision and shows on the map;
    - **Background** and **Foreground** are art only.
  - Styles are `*.freeform.tres` files (`MDSFreeformStyle`), found anywhere in the project. Three plain color styles are built in.
- **Stamps** places large sprites anywhere, off the grid: moss bubbles, leaf clusters, ferns, hanging moss, background bubbles, foreground silhouettes.
  - Click or drag to place. The stamp the next click places follows the mouse, half see-through and outlined: moving the mouse places nothing, only a click does. Shift removes stamps (no preview then).
  - **Random** (on by default): each stamp is any sprite of the category, a little bigger or smaller (80% to 120% of the **Size**), flipped or tilted. Off: every stamp is the one sprite you pick in the list under it, exactly at the Size, upright and not flipped.
  - The stamp placed last is selected: drag its handles to resize it.
  - Pick the category in the fill list, a **Size**, and a layer: behind the terrain, in front of it, or foreground.
  - Stamp sets are `*.stamps.tres` files (`MDSStampSet`).
- **Animated** places animated objects (`MDSAnimatedProp`): trees swaying, bushes, banners, lamps, waterwheels.
  - Their art is made like a character's: **New...** asks for a file (`*.animated.tres`) and opens **Set up animations...**, where you add spritesheets (or picture frames, or an Aseprite file) and pick the frames of **idle**, its loop, and **pass**, which plays while something passes through the object (a bush rustling). **Edit...** opens the picked object's animations again; every object placed from it changes with it.
  - **Plays** says when it animates: **Always** (idle loops, whatever passes); **When passed through** (still on its first frame, it plays pass while the player, an enemy or a boss is in it, and rests again once the last one has left and the round is over; with no pass animation it plays idle then); **Always, and when passed through** (idle loops, pass plays while something passes through, then idle again). A pass animation set to Loop plays over and over while something is in it; without Loop it plays once each time something comes in. **Passed by** ticks who sets it off: **Player**, **Enemies**, **Bosses**. They set it off only while they move in it or act there (attack, or do a move); one standing still in it doesn't (the object's `min_speed`, 20 px/s, says how fast is moving; 0: being in it is enough). Both apply to the next objects placed and to the selected ones (one undo step).
  - Pick the object in the fill list (it shows its first frame), a **Size**, **Flip**, and a layer: **Background (behind terrain)** or **Foreground (in front of everything)**. The object the next click places follows the mouse; a click places it standing on that spot. It is selected: drag its handles to resize it. Shift+click removes one. With objects selected, another layer moves them there.
  - They are in the scene's `AnimatedBack` and `AnimatedForeground` nodes, the **Animated (background)** and **Animated (foreground)** layers of the Layers list. They animate in the Room view and in Godot's 2D editor. Each starts on a frame of its own, so a row of bushes doesn't move in step.
  - Placed with the Scene dock anywhere else in a room, an `MDSAnimatedProp` is one of the room's objects (dressing tools stand it on the floor).
- **Foreground** paints a tile layer drawn in front of everything, typically dark silhouettes framing the screen.
- **Erase** removes the top item: a stamp first, then foreground, decoration, terrain, background.

![A cave drawn with freeform terrain, stamps and a foreground silhouette](asset_packs/mossgrove/preview/freeform_cave.png)

**How it's saved:**
- Freeform shapes are `MDSFreeform` nodes that store only their points and style; the visuals and collision are rebuilt when the scene loads, in the editor and in the game. They're grouped under `FreeformBack`, `Freeform` and `FreeformFront`.
- Stamps are plain `Sprite2D`s under `StampsBack`, `StampsFront` and `StampsForeground`.
- The [Mossgrove pack](asset_packs/mossgrove/README.md) provides five styles (mossy rock, pale shell, deep crystal rock, jungle foliage, foreground silhouette) and its clump set.

#### Shader skins

A style can be drawn by shaders instead of textures. Its **Material** exports:

| Export | Meaning |
|---|---|
| `fill_material` | Material of the fill. The fill texture and color still reach it as `TEXTURE` and `COLOR`. |
| `edge_material` | Material of a band built along the outline, `edge_inside` px into the shape and `edge_outside` px out of it |
| `edge_inside`, `edge_outside` | The band's width inside and outside (34 and 30 px) |
| `skip_edges_on_grid` | Edges lying on this grid's lines (your room or paint cell size) get no band: where rock meets the room's outer boundary and runs on into the next room |

The band mesh has `UV.x` along the edge in pixels and `UV.y` across it: 0 at the outline, 1 at the inner edge, negative outside. `COLOR.r` says which way the surface faces (0 up, 1 down) and `COLOR.g` left or right, so one shader can grow grass on floors, light the walls and hang drips under ceilings. `MDSEdgeBand.edge_mesh()` builds it.

The addon ships an example, `shaders/terrain_skin.gdshader`, used by the built-in style **Shader stone (example)**. Its fill pass paints lit, bevelled cut stone in world space, so neighbouring shapes join without a seam. Its edge pass grows grass on floors, puts a lit bevel on walls, and casts shadow with drips under ceilings. Copy it to make your own skins, or point `fill_material` and `edge_material` at any `ShaderMaterial`.

![The example shader skin](docs/terrain_skin.png)

#### Collision: roles, layers and one-way ledges

A freeform style says what its shapes are for and how they collide. These are the **Collision** exports of `MDSFreeformStyle`:

| Export | Default | Meaning |
|---|---|---|
| `role` | `TERRAIN` | `TERRAIN`: solid ground, part of the room's silhouette on the map. `PLATFORM`: a ledge, listed as a platform rather than drawn into the silhouette. `DECOR`: drawn only; it never collides and never counts as terrain. |
| `collision_layer` | 1 | Physics layers of the shape's `StaticBody2D` |
| `collision_mask` | 1 | Physics layers it detects |
| `one_way` | off | Bodies jump up through the shape and land on its top, like a ledge |
| `one_way_margin` | 16 | How far a body may sink into a one-way shape and still be pushed onto it |

- The defaults are the old behaviour, so existing `.freeform.tres` files load unchanged. Styles that marked ledges with `metadata/one_way_platform = true` still count as one-way platforms.
- The Room view's style list shows the role, for example "Garden ledge (platform, one-way)". In **Edit** mode, the tops of one-way shapes are dashed.
- **Role** (Freeform tool) overrides the style for new shapes, and for the selected shape in Edit mode: terrain, one-way platform, two-way platform or decoration. The override is stored on the `MDSFreeform` node (its **Collision override** exports), so undo, copies and saves keep it.
- Games find their ledges with `MDSFreeform.platforms_in(room)`, which looks inside the item groups too. `MDSFreeform.terrain_in(room)` and `MDSFreeform.shapes_in(room)` do the same for ground and for every shape. On a shape, `is_platform()`, `is_terrain()`, `is_one_way()` and `get_role()` combine the style and the override.

```gdscript
for ledge in MDSFreeform.platforms_in(room):
    print(ledge.name, " is one-way: ", ledge.is_one_way())
```

#### Outlines that cross themselves

Godot can't fill or collide with an outline that crosses itself. `Polygon2D` draws nothing, and `CollisionPolygon2D` logs "Convex decomposing failed!" and collides with nothing. That happens easily: a thin arch whose rounding folds over itself, or points dragged across each other.

- In the editor such a shape is drawn with a **red outline**. It gets a node warning, and a warning in the Output names it.
- The **Issues** tab lists every one under **Geometry**, for example "Cave_03: freeform shape Freeform/Shape4 crosses itself (no fill, no collision)". It also lists twisted `CollisionPolygon2D`s of static bodies in room scenes, by node path. Clicking an issue jumps to the room.
- **Repair** (Freeform tool) untwists the selected shape and **Repair all** every shape of the room. Clipper unties the outline. The largest part stays in the shape, other parts become shapes of their own with the same style and settings, and slivers under 400 px² are dropped. Ctrl+Z undoes it.
- In code: `shape.is_outline_simple()`, `MDSGeometry.is_simple(polygon)` and `MDSGeometry.untwist(polygon)`.

#### Convert to freeform

Block a room out fast with tiles, rectangles or collision polygons, then make it organic. **Convert to freeform...** (Room view) turns its terrain into freeform rock and keeps its layout:

- **Rock.** It takes the solid tiles of the Terrain layer, the static bodies, and solid freeform shapes with Smooth off (a blockout drawn with Rectangle). These join into as few shapes as they make, running on 96 px past the room's edges. Then:
  - corners become bowls (inside corners) and rounded lips (outside corners);
  - walls bulge, ceilings sag and hang in lobes, floors rise in low mounds now and then.
- **Kept clear:** rock never grows into these.
  - **Doorways:** every gap in the room's outline, gates or not, with a 300 px corridor inside it.
  - The space above every platform.
  - **Objects:** every object in the room (its sprites or shapes) with a margin, more for objects that stand (save points, NPCs...) and for bosses. Mark any other area with an `mds_protected` group or metadata. A `ReferenceRect` marked that way protects its rectangle.
- **Floors stay put** under everything standing in the room, within 2.5 px. Where rounding or growth would move one, that stretch is pinned and the rock is designed again.
- **Platforms** become one-way freeform ledges with exactly their old top and a rounded underside. This covers one-way bodies, one-way tiles and blockout shapes with the Platform role.
- **Background** and **Foreground** tiles can become freeform shapes of a style too, or stay tiles.
- **Every outline is checked** (see above); a mass whose rounding would fold over itself is tried again more gently.

The dialog sets the rock, ledge, background and foreground styles. It also sets the growth (0 % rounds corners only), the inside and outside corner radii, the seed, and whether to fill outside the room's shape (below). **Old terrain** is either:

- **kept hidden:** the tiles move to a disabled `TerrainBlockout` layer, and the bodies are hidden and taken out of physics, all still in the scene. The scanner and the checks skip them.
- **removed.**

**Preview** applies it so you can look; **Cancel** takes it back out. It's one step of the Room view's undo. Static bodies with a script or a sprite are objects, not terrain, and stay. So do moving platforms (`AnimatableBody2D`). Override this with `mds_convert` metadata (`true` or `false`) or the `mds_convert` group.

The algorithm is `MDSFreeformConverter` in `core/`, so tools and CI can run it on any room:

```gdscript
var painter := MDSRoomPainter.open("res://rooms/cave_02.tscn")
var conv := MDSFreeformConverter.new()
conv.rock_style = load("res://styles/mossy_rock.freeform.tres")
conv.use_world_room(world, "Cave_02")   # the room's shape and gates
print(conv.convert(painter))            # {rock, ledges, openings, old, warnings...}
painter.save()
```

#### Decorate freeform and scenery shapes

**Decorate freeform...** (Room view) places scenery relative to the room's freeform rock:

- **Hanging:** a stamp category (ivy, hanging moss...) hung under ceilings and ledges.
- **Floor plants:** stamp categories (ferns, flowers, grass, moss...) along floors.
- **Structures:** background shapes in a style of your choice:
  - broken columns, ruined arches, garden walls and mounds standing on flat floors, with leaf stamps on top;
  - stalactite curtains under flat ceilings.
- **Foreground:** leaf silhouettes framing the room's free corners, in front of everything.

**Density** and **Seed** tune it, and **Preview** shows it before you keep it. It keeps out of the same areas Convert to freeform protects: doorways, the room above platforms, and every object. Everything goes into the Room view's item groups, as shapes and stamps you can edit afterwards. Running it again replaces what it placed before, so the same seed gives the same room. The dialog guesses the categories from the stamp set: stamps anchored at their top hang, and stamps anchored at their bottom stand.

The structures come from **scenery shape generators** (`MDSShapeGenerators`), which are also in the **Freeform** tool's **Shape** list, under **Scenery**: pick **Column**, **Arch (broken)**, **Garden wall**, **Mound** or **Stalactite curtain** and drag its box. Standing shapes stand on the box's bottom; stalactites hang from its top. Every outline they make is simple.

In code: `MDSFreeformDecorator` (with `use_world_room()` and `decorate(painter)`), and `MDSShapeGenerators.make(kind, box, rng)`, which returns `{points, smooth}`.

#### Trace a drawing

Sketch a room in any paint program, then let MDS draw it. **Trace drawing...** (Room view) turns a picture into the room's terrain, background and foreground. You can also drop an image on the Room view, from the FileSystem dock or straight from your file manager.

- **Draw with** sets how the drawing goes into the room:

  | Draw with | Each color becomes | Picked per color |
  |---|---|---|
  | **Freeform styles** | freeform shapes in a style: textured rock, moss, ledges | a freeform style |
  | **Solid colors** | freeform shapes filled flat with a color | a color (the drawing's own by default) |
  | **Tiles** | tiles on the room's grid. Terrain and platforms go on the Terrain layer; background and foreground go on theirs. | a tile fill: solid tiles of its own color, a terrain (autotiled), random tiles of a kind, or the tiles picked in the tile palette (a spritesheet) |
  | **The drawing itself** | the picture, as it is drawn | nothing |

- **The drawing itself** keeps your art. Three pictures go into the room (`MDSDrawing` nodes in the scene's `Pictures` node), each keeping one layer's colors: one behind the terrain, one at its depth, one in front of everything.
  - **Cut out the paper** makes the paper transparent. A shader does the cut out, so the picture stays as sharp as its file and the scene stores only the colors.
  - **Collision for its terrain** gives the terrain colors invisible freeform shapes that follow the drawing's outlines, like `CollisionPolygon2D`; platform colors get one-way ones. They draw nothing in the game, and the editor outlines them. Edit them with **Freeform > Edit**.
  - A drawing from outside the project is copied next to the room's scene (`<room>_drawing.png`), so the scene can link to it.
- **Colors are layers.** The dialog lists the drawing's colors, each with its share of the picture, a layer, and what it is drawn with. By default:

  | Color in the drawing | Becomes |
  |---|---|
  | black, grey, brown | solid terrain |
  | red, orange, yellow | one-way platforms |
  | green | background |
  | blue, purple | foreground |
  | white, transparent | nothing (paper) |

  Change any of them; two greys can be two rock styles. The soft edges a paint program leaves join the colors on either side instead of becoming colors of their own.
- **Fit:** the drawing covers the room's box on the map, stretched or keeping its proportions.
  - **Fit what is drawn** (on by default) leaves out the empty paper around the drawing, so what you drew fills the room's width and height.
  - A frame in one color around the edge (a scanned page, a background fill) counts as paper.
- **Fast on busy pictures:** a picture full of specks, grain or noise traces in well under a second. Specks below **Smallest shape** are dropped before the outlines are made.
- **Holes stay open.** A cave drawn inside rock stays a cave. A freeform shape has no holes, so the rock is cut in two down the middle of the cave, and the halves meet with no outline and no rounding along the cut (the shapes' `mds_seams` metadata).
- **Rock at the drawing's edge** runs on past the room's edge (**Run on past edges**, 64 px), out of the camera's sight.
- **Detail** goes from smooth outlines with few points to following every wiggle. **Smallest shape** drops specks. **Round outlines** off keeps straight edges, for a blockout.
- **Preview** traces it so you can look; **Cancel** takes it back out. A trace is one step of the Room view's undo.
- **Replace the last trace** removes what an earlier trace made and keeps everything else, so you can redraw and trace again. Shapes and pictures carry `mds_traced` metadata; traced tiles are listed in their layer's `mds_traced_cells` metadata. The room remembers its drawing and how it was drawn (`rooms[id].drawing` and `drawing_output` in the world file) for next time.

The algorithm is `MDSDrawingTracer` in `core/`, so tools and CI can trace any room:

```gdscript
var painter := MDSRoomPainter.open("res://rooms/cave_02.tscn")
var tracer := MDSDrawingTracer.new()
tracer.load_image("res://drawings/cave_02.png")
tracer.target = Rect2(0, 0, 2304, 1296)   # the room's box
tracer.styles[MDSDrawingTracer.Layer.TERRAIN] = load("res://styles/mossy_rock.freeform.tres")
# Or: tracer.output = MDSDrawingTracer.Output.TILES (or COLORS, PICTURE)
painter.checkpoint()
print(tracer.apply(painter))              # {terrain, platform, background, foreground, tiles, pictures, collision, removed, removed_tiles}
painter.save()
```

#### Environment effects

Thirty-one effects bring rooms to life: weather, hazards, scenery in motion, and parallax, animated, creature and machinery backgrounds. Ten of them are made after Hollow Knight: Silksong's places (see [Silksong-style effects](#silksong-style-effects)). The same list has a **bench** to save the game at (see [Benches, saving and the map](#benches-saving-and-the-map)). Each one is a node that draws a rectangle with a shader from `shaders/environment/`, animated in the editor too.

| Effect | Node | What it does |
|---|---|---|
| Dust storm | `MDSDustStorm` | Banks of dust blown from one side in gusts, with wisps, grit and pale motes, like the wind-scoured wastes of Silksong's Sands of Karak. `blows_toward` sets the side; `push` shoves the player downwind, harder in gusts. |
| Rain | `MDSRain` | Slanting rain at three depths, splashes along the bottom edge (put it on the ground) and a low mist |
| Lightning | `MDSLightning` | Forked bolts behind the terrain, the sky flashing and flickering, an optional `thunder` sound after a delay. `strike()` and `struck(at)` for scripted storms |
| Snowfall | `MDSSnowfall` | Soft flakes at four depths swaying down; `blizzard` drives them sideways in streaks |
| Fog / mist | `MDSFog` | Drifting fog, or mist lying along the bottom (`ground`) |
| Embers / ash | `MDSEmbers` | Embers rising and flickering out, ash drifting down, or sparks (`kind`) |
| Fireflies / spores | `MDSFireflies` | Glowing motes wandering and blinking: fireflies, spores, glitter |
| Falling leaves | `MDSFallingLeaves` | Leaves or petals tumbling down, showing their paler backs |
| Light shafts | `MDSLightShafts` | God rays slanting down from above, with dust motes in them |
| Heat haze | `MDSHeatHaze` | Everything behind it shimmers, rippling upward |
| Steam vent | `MDSSteamVent` | A vent forcing out hot steam under pressure: wisps, a warning glow, then a jet (white-hot at the vent, cooling to a dark red crest, glitter thrown up along it) that throws the player (`launch_speed`) and scalds them (`damage`). It repeats (`rest_time`), blasts constantly, or waits for `erupt()`; `phase_offset` lets a row of vents take turns. Rotate it to blast sideways or down. |
| Lava pool | `MDSLava` | Molten rock with crust plates, glowing cracks, bursting bubbles, a heat glow and embers; `liquid` switches to magma, acid or cursed ooze. It hurts every `damage_interval` |
| Waterfall | `MDSWaterfall` | A sheet of water falling straight down: straight sides and straight streaks racing down it, so the flow never curves. It has white water at its lip and foot, mist, and what's behind is bent through it in straight strips. `push_down` presses the player down |
| Hot water falls | `MDSHotWaterfall` | Scalding mineral water falling straight down, with straight sides and streaks: milky and pale where it runs thick, with a warm glow deep in it. Steam pours off its whole length and billows up from its foot, and the air around it wavers in the heat. It scalds (`damage`, `damage_interval`), and `push_down` presses the player down |
| Falling rocks | `MDSRockfall` | Stones break off at the top of the rectangle (put it under a ceiling) and drop, tumbling, to crash on the ground in a puff of dust and a spray of chips. They pile up there as rubble resting on its bottom edge, and pebbles trickle down between them. `rate`, `rock_size`, `gravity`, `rubble` and `rubble_height`, `dust`, `pebbles`. With `activation` PLAYER_INSIDE it's a cave-in as the player comes near. With `damage`, it hurts |
| Lava falls | `MDSLavaFall` | Molten rock pouring straight down over a ledge, slow and thick, with straight sides. It has a white-hot core and straight orange streaks; dark crust rides down it in long straight strands, glowing where they meet. Each lane of it slides at its own pace (faster in the middle), so nothing on it bends. It splashes molten drops where it lands, glows, sends up embers, and the air wavers in the heat. `liquid` switches it to magma, acid or cursed ooze. It burns (`damage`, `damage_interval`) |
| Water | `MDSWater` | A pool: a rolling surface, refraction, a deeper tint toward the bottom, caustics, bubbles; `drag` slows bodies in it |
| Bench / save point | `MDSBench` | A bench to rest on, after Silksong's: an iron bench with a cushion and a lantern that flickers and lights it, motes drifting up. At it, **Up** sits the player down: the game is saved, health restored, and the bench glows and sends up threads of light. See [Benches, saving and the map](#benches-saving-and-the-map) |
| Silk threads | `MDSSilkThreads` | Strands of silk drifting and turning in the air, light running along them, threads hanging from the top edge with a bead of silk at the end (the Weavenest) |
| Will-o'-wisps | `MDSWisps` | Ghostly flames drifting on slow loops, a flickering tongue of fire trailing behind each and licking upward, a halo lighting the air (the Wisp Thicket) |
| Gnat swarm | `MDSGnatSwarm` | Clouds of tiny gnats buzzing about drifting swarm centres, wings glinting. A swarm near the player gathers around its head (`lure`, `lure_radius`) (Bilewater) |
| Dripping water | `MDSDrips` | Drops gathering under the top edge (a ceiling), swelling, falling and splashing on the bottom edge in a ring and droplets; the ceiling glints wet. Green for bile, orange for molten drips (the Wormways, the Deep Docks) |
| Hanging moss | `MDSHangingMoss` | Leafy strands hanging from the top edge, swaying, a darker layer behind. They part around the player passing through and fall back behind it (`part_radius`) (Greymoor, the Moss Grotto) |
| Swaying grass | `MDSSwayingGrass` | Blades of grass along the bottom edge (the floor) swaying in gusts (`wind`, `sway`), a flower on some. They bend away as the player walks through and spring back (`bend`, `part_radius`) (the Far Fields) |
| Cobwebs | `MDSCobwebs` | Spider webs across the corners (`top_left`... and a whole one in the `middle`), sagging rings, torn pieces, dew glinting. They tremble while the player moves through them, and `stickiness` slows it (the Weavenest, Shellwood) |
| Void tendrils | `MDSVoidTendrils` | Black tendrils writhing up from a pool of darkness on the bottom edge, a violet glow at their rims, motes of void rising. They lean toward the player within `reach`, and with `damage` they hurt (the Abyss) |
| Incense smoke | `MDSIncenseSmoke` | Ribbons of smoke curling up from censers on the bottom edge (`plumes`), spreading as they rise, an ember at each censer, golden ash glinting (the Citadel's choral chambers) |
| Forge sparks | `MDSForgeSparks` | Sparks spraying from `source` in a fan (`angle`, `spread`), arcing down and bouncing off the bottom edge, white-hot cooling to red. A steady stream or `bursts`; with `damage` they burn (the Deep Docks) |
| Parallax background | `MDSParallaxBackground` | Layers behind the room, the far ones moving slower: sky, mountains, hills, forest, city, ruins, cave rock, dunes, clouds, fog, stars, or your own pictures (see [Parallax backgrounds](#parallax-backgrounds)) |
| Creatures | `MDSCreatures` | A background of glowing creatures for boss rooms, one kind at a time: bees, spiders, small birds, bats, jellyfish, owls... 20 kinds. Each carries a light over its habitat, and they stir as the player moves about (see [Creature backgrounds](#creature-backgrounds)) |
| Machinery background | `MDSMachineryBackground` | Giant machinery far behind the room, one kind at a time, fixed in the world and moving by time alone. There are 20 gothic machines for Castlevania-style castles (giant wheels, clockwork, clock faces, pendulums, bells...) and 20 sci-fi ones for Metroid-style stations (turbines, reactor cores, gyro rings, specimen tanks, warp portals...). See [Machinery backgrounds](#machinery-backgrounds) |
| Animated background | `MDSAnimatedBackground` | A soft, out-of-focus background in motion, drawn by a shader: 20 styles, from bokeh lights, an aurora and a nebula to a blood moon and an arcane vortex for boss rooms, or your own picture blurred (see [Animated backgrounds](#animated-backgrounds)) |

Three ways to use them:

- **Like any node:** Add Child Node, search "MDS", and set it up in the Inspector. `size` is the area it covers.
- **Drag and drop in the Room view:** pick the **Effects** tool and drag an effect from its list onto the room.
  - Or pick one and click: it is placed and selected, and dragging right away moves it. While it is picked, the area it would cover follows the mouse: only a click places it. The list then goes back to **No effect**, so clicks select and drag effects again, the new one too. To place another, pick it again; **Ctrl+click** keeps it picked to place several. Esc drops the pick.
  - Click an effect to select it; its settings open in the Inspector. Drag it to move it, and drag the handles on its sides and corners to resize it (Shift on a corner keeps its shape); Delete removes it. Most effects cover the whole room, so they stack: click the selected one again (without dragging) to select the next one under the mouse. Shift+click selects even while an effect is picked.
  - **Remove all** takes every placed effect out. **No effects here** turns the area's weather off in this room (its weather: `none`).
  - Effects are saved under the room scene's `Effects` node and are part of the Room view's undo. Effects elsewhere in the scene are left alone.
- **As an area's weather** (see [Area weather](#area-weather)).

Every effect has `intensity` and `activation`:

- `ALWAYS`;
- `PLAYER_INSIDE` fades it in while the player is within `trigger_margin` px of it, and out when they leave;
- `MANUAL` waits for `start()` and `stop()`.

`fade_time`, `seed_value` and `preview_in_editor` go with them. Weather effects also draw a fainter far plane behind the terrain (`far_plane`, `far_z`) for depth.

**Forces.** Effects that push or hurt act on the nodes of `affect_groups` (default `player`) whose position is inside them. They report those nodes with `body_entered_effect`, `body_exited_effect` and `body_hurt`.

- Wind moves a `CharacterBody2D` with `move_and_collide`, so it never goes through walls.
- A steam jet raises its `velocity` along the jet.
- Lava and steam call `take_damage(amount)`.

To handle them yourself, implement any of these on the player:

```gdscript
func mds_environment_push(velocity: Vector2, delta: float, effect: MDSEnvironmentEffect) -> void: ...
func mds_environment_launch(velocity: Vector2, effect: MDSEnvironmentEffect) -> void: ...
func mds_environment_hurt(amount: float, effect: MDSEnvironmentEffect) -> void: ...
```

The shaders work on their own too. Put one on any `CanvasItem` and set `rect_origin` and `rect_size` (the rectangle, in the item's own pixels), or let `MDSEnvironmentEffect.add_quad()` do it. They share `mds_env.gdshaderinc`: noise, cellular noise and the soft edge.

#### Silksong-style effects

Ten of the effects are made after places in Hollow Knight: Silksong. Four cover whole rooms and work as area weather (silk threads, will-o'-wisps, a gnat swarm, dripping water); the others are placed where they belong: moss under a ceiling, grass on a floor, webs in a corner, tendrils in a pit, smoke on a censer, sparks at a forge.

![Silksong-style effects](docs/silksong_effects.png)

Several react to the player, or to any node of `affect_groups`:

- **Swaying grass** bends away as it walks through, and **hanging moss** parts around it.
- **Void tendrils** lean toward it once it is within `reach` px, and hurt with `damage`.
- **A gnat swarm** drifts over to gather around its head.
- **Cobwebs** tremble as it moves through them, and slow it with `stickiness`.
- **Forge sparks** burn with `damage`.

Your own effects can do the same: `body_points(count, margin)` gives where the nearest bodies are in the shader's pixels, and `send_bodies(margin)` sends them to it as `bodies` (a `vec2[4]`) and `body_count`.

The five presets (`weavenest`, `bilewater`, `wisp_thicket`, `deep_docks`, `wormways`) set an area's weather in one go.

#### Fill outside the room's shape

An L-, T- or U-shaped room's scene covers its whole bounding box, but the box's cells outside the room's shape on the map belong to the neighbouring rooms. **Fill outside shape** covers them with freeform shapes of the style picked next to the button, typically a dark "deep ground" style.

- The shapes run on past the box's edges and sit in the Freeform group, so they draw over the rock's edges.
- They are decorations: they never collide, whatever their style, and the map silhouette, the scanner and the checks ignore them. A passage can still lead into that area.
- They remember the shape they were made for. When the room's shape changes on the map, the Room view redoes them as it opens the room (undoable), or press the button again.
- **World settings > Notch fill style** makes **Create scene** fill new irregular rooms this way. Convert to freeform's dialog offers it too.

#### Checking a room with physics

The progression checks work on the room graph: they know a door exists, not whether rock closes it. **Check room** (Room view) and the **Geometry** issues test the room's real geometry. The room's tile layers, solid freeform shapes and static bodies are copied into an off-screen physics space, and then:

- **Gates:** every gate must be open at its edge of the room. The check looks for the longest gap along the inside of the edge, 256 px either side of the gate. A side gate needs the player's height plus 8 px; a floor or ceiling gate needs the player's width plus 16 px.
- **Platforms** (one-way bodies and freeform shapes with the Platform role):
  - a body landing on one must stop at its top (±3 px);
  - it needs **head clearance** above (90 px by default).
- **Standing objects** (save points, benches, shops, NPCs, spawn points, nodes in the `mds_stands` group) must have ground within 48 px under them and must not be buried.
- **Climbs:** a player-sized body jumps, steering in the air, from floor to floor. It starts where the player lands after coming in through each gate. Every exit up out of the room must be reached.

**Check room** marks problems in the view. With **Reachability** on, it draws every floor the player gets to in green and the rest in red. The marks clear at the next edit.

The **Issues** tab runs the same checks on every room in the background, one room per frame, under **Geometry**. A room is checked again when its scene, its shape, its gates or the player settings change.

- In non-linear mode, the passages are the room's map gates. Turn the checks off in **World settings > Geometry checks**.
- In MetSys mode, they are the room's MetSys passages. Turn the checks off in **Scan > Check room geometry**. The player settings are under **Scan > Player settings for the checks...**.

**World settings > Player** describes the player the checks simulate:

| Setting | Default | Used for |
|---|---|---|
| Player size | 32 x 64 | The body that jumps, and how wide openings must be |
| Jump velocity | 700 px/s | The jump |
| Gravity | 900 px/s² | The jump (with 700 px/s, it rises 272 px) |
| Max jump height | v² / 2g | Another way to set the jump velocity |
| Run speed | 300 px/s | How far a jump carries sideways |
| Head clearance | 90 px | Room needed above platforms |

They're stored in the world file as `settings.player` (`MapData.mds.json` in MetSys mode). From code or CI:

```gdscript
var check := MDSRoomCheck.new(world.get_setting("player", {}))
check.room_rects = world.get_local_rects(room_id)
check.passages = MDSRoomCheck.passages_from_world(world, room_id)
check.build_from_scene(room_scene.instantiate(), some_node_in_the_tree)
for issue in check.run(room_id):
    print(issue.kind, ": ", issue.message)
check.free_proxy()
```

#### Fit props to floor and Declutter

Generated or quickly dressed rooms end up with props floating, sunk into floors, or standing inside each other. Two Room view buttons fix that. Both are undoable (Ctrl+Z) and saved with the room:

- **Fit props to floor** stands every object that stands on the floor under it, or lifts it out of the ground it is sunk in. That covers save points, shops, NPCs, benches, spawn points and nodes in the `mds_stands` group. It then steps the object along its floor out of any platform. Hanging things and enemies are left alone.
- **Declutter** takes objects in order of importance. Each one that overlaps something already placed steps sideways along its own floor to the nearest clear spot, at least 8 px from everything:
  1. Doors, gates, machines (lifts, ladders, ropes, bridges, levers...), `mds_protected` and `mds_fixed` nodes, and path-moved bodies never move.
  2. Enemies and bosses never move either: their patrols start where they stand.
  3. Objects that stand move first.
  4. Everything else moves next, bigger first, and must also keep clear of the platforms.

  A decoration (no collision, no script, no groups) with nowhere to go is removed; anything else stays where it is. Art drawn behind the room (z below 0), static bodies (terrain and platforms) and objects wider than 700 px aren't objects.

Objects are measured by their visible art: sprites count their non-transparent pixels, not the margin around them. The floor comes from the room's terrain as the physics checks see it: tiles, freeform shapes by role, and static bodies, never the objects' own bodies.

The **Issues** tab lists objects that stand in or behind each other (*Geometry: objects overlap*), found when scenes are scanned.

For rooms generated at runtime, an **`MDSRoomDresser`** node does both as rooms load. As a child of `MDSWorldGame` it dresses every room; anywhere else, the room it is in. From code, `MDSRoomDressing` has `fit_to_floor()`, `declutter()`, `overlaps()` and `apply()`, with `ground_check()` building the ground.

#### Saving without losing anything

Room scenes are saved by instancing them and packing them again, and two things used to get lost silently. **Save** in the Room view, **Create scene**, **Write to scene** and the automatic gate nodes now all go through `MDSWorldSceneTools.repack_safely(root, packed, path)`, which:

- **keeps properties set inside instanced scenes.** A room may set properties on nodes inside a scene it instances (a weather scene's thunder volume, a particle amount) without marking that instance as having editable children. Packing drops those unless the instance is marked, so it is marked: the file gains an `[editable path="..."]` line and nothing else changes.
- **refuses to save a node that lost its script.** When a script fails to load (a compile error, or an autoload it needs that isn't loaded, as when a tool runs with `--script`), the node loads without it and would be saved with `script = null`. The scene is not saved, and the status line names the node.
- **keeps the scene's UID**, also from tools and CI, where Godot's UID cache can be out of date.

The Room view also updates the shapes and stamps that are still there in place instead of re-creating them, so saving an unchanged room leaves its file unchanged.

**Big scene files.** When Godot's editor saves a text scene or resource over 512 KiB, it warns that it is "large on disk, likely because it has embedded binary data". In a room scene that is nearly always tiles:

- **Each tile takes 16 bytes of the scene, a hidden layer's too.** A tall room of 90 by 315 tiles filled from edge to edge (**Fill background**) holds 28,000 tiles: 443 KiB.
- **The Room view says what is in a big room** when it opens or saves it, in orange above **Generate cave**: its layers, the biggest first, the hidden ones marked (`MDSRoomPainter.size_note()`).
- **Clear hidden tiles** shows there when hidden layers make the scene big: a layer with its eye shut in the Scene dock, or Visible off in the Inspector. Its tiles never show, but every one is saved. The button removes them and saves; Ctrl+Z brings them back. A tall room whose hidden Background was filled with a solid color (28,000 tiles) went from 541 KiB to 98 KiB.
- **Clear background** (beside **Fill background**) empties the Background layer. Erase or clear what the room doesn't show, or split a very big room.
- **Erased tiles leave the file.** A tile layer outside the scene tree keeps erased cells as empty entries until it updates, and older versions saved them, so a room kept every tile it ever had. `repack_safely()` drops them now; save the room once to shrink it.

#### Changes made in the editor

What you change in the room's scene in Godot's editor shows in the Room view a moment later: nodes moved in the 2D editor, tiles painted with the TileMap editor, an effect's settings changed in the Inspector, nodes added or deleted.
- **It works from the scene open in the editor**, changes not saved yet included. Opening a room whose scene is open in an editor tab paints that scene, not the file.
- **The Room view's own changes stay.** Changes not saved yet in the Room view are merged with the editor's, tile by tile and item by item (stamps, shapes, pictures, free tiles and effects, by name). Where both changed the same tile or item, the editor's change wins.
- **Undo** in the Room view undoes its own changes, not the editor's.
- **Saving** takes in the editor's changes first, so it never writes over them. The editor's tab then reloads the scene, as before.
- The view, the tool and the selection stay as they were.
- **The Inspector is left alone.** The Room view's stamps, shapes and effects are changed in place, never remade. An effect shown in the Inspector stays there, its sections (Look, Light, Behavior...) as they were. A node of the scene you are editing in the Inspector stays there too. Clicking the selected effect in the Room view shows it in the Inspector again.
- It follows the editor's undo history, so a change made by a script that keeps no undo step shows when the room is opened again. In code: `MDSRoomView.sync_from_scene(root)` and `MDSRoomPainter.rebase_onto()`.

### Editing

| Input | Action |
|---|---|
| `V` / `R` / `E` / `G` / `P` | Select, draw room, extend room, gate, pin tools |
| `B` / `X` | Paint brush, eraser (Shift+stroke: new room; `[` / `]`: brush size) |
| Drag room | Move (snaps its top-left corner to the grid) |
| Drag handle | Resize a rectangle of the selected room |
| Drag from a gate | Connect to another gate; `Shift`+drag moves the gate along the edges |
| Double-click | Open the room's scene (or create one) |
| `Shift`+click | Route from the selected room |
| `Delete` | Delete the selected gate, else the selected room |
| `Ctrl+Z` / `Ctrl+Y` | Undo / redo (100 steps) |
| `Ctrl+D` | Duplicate the room |
| Arrows | Nudge the room one grid step (the rooms selected together: one paint cell) |
| `Ctrl`+click / `Ctrl`+drag on empty space | Add a room to the selection or take it out / select the rooms in a box |
| `Ctrl+A` / `Esc` | Select every room of the layer / let them go |
| Drag one of the rooms selected together | Move them all (they stop against other rooms; doors where they touch) |
| Wheel, middle/right drag, drag on empty space | Zoom, pan |
| Right-click | Open/create/assign scene, play from here, fit to scene, add gate, set start, route, link, duplicate, delete, pins; the rooms selected together or the room's area: edit them in the Room view, merge them; empty space: import a map image |

Everything saves automatically to the world file. It reloads if the file changes on disk (after a `git pull`, for example).

### Keeping map and scenes in sync (Inspect tab)

- **Fit to scene** resizes the room to the scene's terrain (TileMapLayers and static collision).
- **Import from scene** adds or moves map gates to match the scene's gate nodes. Any node named `left1`, `right2`, `top1`, `bot1` or `door1` counts, as do nodes in the `mds_gate` group and `MDSGate` nodes. Connections can come from `mds_to_room` / `mds_to_gate` node metadata.
- **Gate nodes follow the map automatically.** Adding or connecting a gate on the map adds the matching `MDSGate` nodes to the rooms' scenes. That covers the Gate tool, **Add gate**, **Add doors between touching rooms** and **Auto-connect facing gates**. They go under a `Gates` node, at the gate's map position, with a collision shape across the doorway.
  - A closed scene is saved right away, keeping its UID.
  - A scene open in an editor tab gets the nodes as an unsaved edit that the scene's own Ctrl+Z undoes; save it as usual.
  - A plain node already named like the gate becomes an `MDSGate`: an `Area2D` gets the script, and any other `Node2D` is replaced, keeping its name, position and children. Nodes with a script and instanced scenes are left alone.
  - Nodes that are already there are never moved or deleted.
  - Undoing the change on the map (or deleting the gate) takes the added nodes back out, as long as the scene hasn't been edited since.
  - Turn it off in **Scenes > World settings > Auto-add gate nodes**.
- **Write to scene** does the same on demand. It also moves every gate node to its map position, and refuses a scene that's open in an editor tab.
- Each gate row has its name, its target, **requires** (abilities or keys), **One-way**, unlink and delete.
- **Room ID** is the id your game uses (Hollow Knight uses scene names like `Crossroads_01`). Renaming it updates every gate that points to it.
- Saving a room scene rescans it, so markers, terrain and gate checks stay current.

### At runtime: MDSWorldGame (no MetSys needed)

Non-linear mode comes with its own game runtime. **`MDSWorldGame`** is the counterpart of MetSys' `MetSysGame`, and it reads the same `.mdsworld.json` you edit in the panel. **Scenes > Create game scene...** generates a runnable one: an `MDSWorldGame` root with a placeholder player, a following camera, a room camera with a camera director, area music, sound effects, and a UI with an in-game map, area titles and objective banners. Swap in your player and press F6.

```
Game (MDSWorldGame)     world_file, starting_room, starting_gate, player, camera, map_view, room_camera
├── Player              any Node2D; CharacterBody2D velocity is reset on room changes
│   └── Camera2D        limited to the room (by the RoomCamera, or its bounding box without one)
├── RoomCamera (MDSRoomCamera)   irregular-room zones and room transitions
│   └── Director (MDSCameraDirector)   framing fights
├── Music (MDSMusic)    area music
├── Sfx (MDSSfx)        sound effects (silent until the sound bank has sounds)
└── UI                  Map (MDSWorldMapView), AreaTitle, ObjectiveBanner
```

It handles:

- **Rooms:** one room scene loaded at a time, placed at its world position, so world coordinates match the map in every room. It starts in `starting_room` (or the world's start room) at `starting_gate`, the room's save point, or its middle. There's an optional fade between rooms.
- **Transitions:** every `MDSGate` in a loaded room is wired up automatically. Entering one loads the target room and spawns the player just inside the entry gate. A short cooldown stops players bouncing straight back. A gate entered during the cooldown is taken once it ends, if the player is still in it or went through it, so the player never falls out of the room.
- **Momentum and vertical gates:** the player is held still during the transition and keeps its velocity (`keep_momentum`), so a run or a jump carries into the next room.
  - Coming up through a hole into the floor of the room above (its `bot` gate), the player gets at least `up_exit_speed` (650 px/s) upward.
  - It is also set down at the rim of the hole, on the nearest floor beside it within reach of that hop (`land_beside_holes`, on by default), as in Hollow Knight. Otherwise, with nothing pushing it sideways, it would fall straight back through the hole into the room below. A room with no floor beside the hole keeps the player over it. In code: `MDSWorldGame.ledge_beside(gate)`.
  - Dropping in through a ceiling gate (`top`) never pushes the player upward.
  - Floor and ceiling gates need a gap in the terrain: the player has to reach the gate's area at the room's edge.
- **Missing gate nodes:** a gate connected on the map with no `MDSGate` node in its scene prints a warning naming the room and gate.
- **Seamless rooms** (`seamless_rooms`): walking into a touching room loads it without a gate.
- **Open worlds** (`stream_rooms`): the rooms around the player stay loaded, in place beside the room it is in, so a side-scroller's world goes on with no loads and no walls between its rooms.
- **Areas that close on themselves** (area value `ring`): `true` from its first room's left edge to its last one's right edge, or `{"x": 0, "width": 8960}`. Walking on past one edge comes in at the other, the rooms there loaded beside as any others: a walk all the way round a tower. In 2D the picture changes there; MDS 2.5D stands the area up as a real circle, and there is no cut.
  - **What is loaded:** the rooms on its layer within `stream_margin` (640 px) of its rectangles. They load in the background (`ResourceLoader` threads), one put in per frame, and the ones left far behind are freed. Keep `stream_margin` at least half the view, so the camera never shows a room before it has loaded.
  - **Walking on:** walking into one makes it the current room where it is: nothing is loaded again, the player keeps going as it was, and the camera glides over. A gate on the side the two rooms share is walked through, not taken. Rooms not loaded yet, doors (`interact` gates) and linked gates work as before.
  - **The camera** looks across the room and the rooms it touches (`get_camera_bounds()`: their bounding box), with an `MDSRoomCamera` or a plain `Camera2D`.
  - **The rooms around** have their enemies and objects running, their 2.5D, and their own object ids (`object_id()` knows which room a node is in). They get the current room's weather, backgrounds and darkness only once the player is in them. Their gates lead nowhere until then.
  - **Locked passages:** a gate's requirements only stop gate transitions, so lock a passage between rooms loaded together with an `MDSGateBarrier` (a door the player can't walk through).
  - **In code:** `streamed` (room id -> node), `room_streamed(id)`, `get_stream_neighbours(id)`, `is_stream_ready()` and `clear_streamed()`. Loading a save and going back to a bench clear them.
- **Requirements** (`enforce_requirements`): gates whose map requirements the player lacks emit `transition_blocked(transition, missing)` instead.
- **Progress:** `grant_ability()` / `has_ability()`, `store_object()` / `is_object_stored()` for collected items and opened walls (`object_id(node)` gives stable ids), visited rooms and the current area.
- **Presentation:** the room's backdrop, weather, darkness and lights, and 2.5D (see below).
- **Saving and continuing:** resting on a bench saves the game. A game started again continues on that bench, and the map shows everything explored (see [Benches, saving and the map](#benches-saving-and-the-map)).
- **Save data:** `get_save_data()` / `set_save_data()` restore room, position, abilities, visited rooms, stored objects, the map's reveal state, completed objectives, defeated enemies and bosses, followers, the benches found and the one to come back to. `set_save_data()` works before or after the game enters the tree.
- **Signals:** `room_changed(from, to)`, `area_changed(from, to)`, `room_loaded(room)` (emitted last), `transition_blocked(transition, missing)`, `ability_gained(ability)`, `objective_completed(area)`, `defeated(id, boss)`, `game_saved(save_point)` and `game_loaded`.
- **Helpers:** `load_room(room_or_scene, entry_gate, world_position)`, `get_room_bounds()`, `apply_camera_limits(camera)`, `get_room_name()`.
- **Play from here** works automatically: the game implements `mds_play_from()`.

#### Benches, saving and the map

A save point is any node in the `save_point`, `savepoint`, `save`, `checkpoint` or `bench` group, or named like one (`SavePoint`, `Bench`, `Checkpoint`...).

- **In the editor,** the scanner finds them in every room scene:
  - the map marks them (the **Save Points** filter);
  - the analysis measures how far each room is from one, and warns about boss rooms far from any;
  - **Play from here** starts at the room's save point;
  - **Fit props to floor** stands them on the floor.
- **In the game,** `MDSWorldGame` starts a room at its save point when it has no gate to come in by.

![A bench in the Mossgrove cave, the player resting on it, threads of light rising](docs/bench_save_point.png)

**`MDSBench`** is a save point to rest on, after Hollow Knight: Silksong's benches. It is a wrought-iron bench with a wooden seat, a red cushion, a carved back and a lantern on a hook, drawn and animated by a shader: the lantern flickers and lights the bench, and motes drift up in its light. Place it from the Room view's **Effects** tool (**Bench / save point**): it stands on the floor where you click, and dragging its corner sizes it. You can also add it like any node.

- **At the bench,** a warm rim shows and **Rest** floats above it. **Up** (`rest_actions`: `interact`, `ui_up`, `move_up`) sits the player down:
  - the player is held still on it until a step or a jump (`leave_actions`). A player with `mds_bench_rest(bench)` / `mds_bench_leave(bench)` plays its own sitting animation instead;
  - its health is restored: `heal_full()`, `restore_health()`, or `health = max_health` (`heal_on_rest`);
  - the game is saved there (`save_on_rest`) and "Game saved" shows;
  - the bench glows, threads of light rise from the cushion, and a ring of light spreads out.
- It is in the `bench`, `save_point` and `lantern` groups: the map, the analysis and Play from here know it, and dark rooms give it a light. `rested(body)` and `left(body)` signal it; `rest(body)` and `leave()` do it from code.

**Saving** (`MDSWorldGame`, Persistence):

- `save_game(bench)` writes the game to `save_file` (`user://mds_save.json`) as JSON. That is every bit of `get_save_data()`, with the room and position set to the bench's. The bench becomes the place to come back to (`respawn`).
- **Continuing:** with `load_on_start` (on), a game started again continues from the save, on that bench. Play from here, and a save your own code loads first, win.
- **The map, as far as the player got:** the exploration file (`exploration_file`, `user://mds_exploration.json`) is written as each room is entered, saved or not. It keeps the rooms visited, the map's reveal, the benches, the world it belongs to and the room the player is in. A restarted game's map shows all of it, rooms explored after the last save too.
- **Explored, on the editor's World map:** **Show on map... > Explored in the last playtest** reads the exploration file the game wrote last. It marks the rooms explored with a check mark and dims the others, and shows the benches found, the pins put on the map, and a pin where the player was. It reads the file again when the editor gets the focus back after a playtest, and the status bar says how many rooms were explored. In code: `MDSWorldGame.read_exploration(world)`.
- **Playtest heatmap:** the exploration file also counts the deaths and the time played in each room (`MDSWorldGame.room_deaths`, `room_seconds`; a paused game counts no time). Set the World map's **Color** to **Playtest (time and deaths)**: each room goes from blue (a moment) to red (the room the playtests spent the most time in), rooms never played stay dark, and each room's deaths show as a number in its corner. The status bar names the room with the most time and the one with the most deaths. The counts add up over playtests until a new game starts.
- `return_to_save_point()` takes the player back to the bench last rested on, for when it dies (the starting room if it never rested). `new_game()` starts over, deleting the save and the explored map. `has_save_game()`, `read_save_game()`, `load_game()` and `delete_save_game()` are there for a title screen.

**The map (`MDSWorldMapView`)** marks each room explored with a check mark (`show_explored_marks`, `explored_mark_color`; rooms only on a bought area map have none), the benches found, the one last rested on brighter (`show_save_points`), and the player with a pin (`player_marker_color`). With **`follow_player`** it is a minimap: it follows the player in a corner of the screen, showing `view_span` px of the world (3000 by default) in a frame. **Scenes > Create game scene...** sets this up: a minimap in the top-right corner, and save and exploration files named after the world (`user://<world>_save.json`, `user://<world>_exploration.json`).

**Items and completion:** the World panel's scan writes the collectibles index into the world file: every item, upgrade, ability, map and secret wall each room holds (`MDSCollectibles`, under each room's `collectibles`). With it the game counts completion without loading a room. `MDSWorldGame.completion()` gives the items, secrets, currency, bosses and rooms found out of their totals, by area too, and a percent weighted by the world's `completion` setting (items and bosses count 1 by default, rooms and secrets 0). The pause menu shows it over the map ("62% complete · Items 1 / 4 · Bosses 1 / 1"), each save keeps a summary and the title screen shows its percent. On the map, `show_item_marks` (on in a new game scene) marks what a room holds once it is visited, or as soon as its area is mapped (`item_marks_when`); taken items are dimmed with a tick (`show_taken_items`), and secret walls show only once found. `show_area_completion` puts each area's percent beside its name. A pickup that isn't `persistent` comes back every visit, so it doesn't count; the Issues tab lists those. An area's map is found with an `MDSMapPickup` (picked up once), an `MDSMapStation` (a board that can be read again) or an `MDSMapEffect` on an item a shop sells; each calls `map_area(area)`, which the exploration file and the save keep.

**Markers on the map:** mark places on the map while the game runs, each with a title and a short description: a boss room, a locked door, a key, a quest's target, the player's own pins. Each marker is a small badge with its kind's icon and color, its title beside it. Pointed at (the mouse over it, or in the middle of the map on a gamepad), its description shows in a box. The game keeps markers like the explored map: they go into the exploration file as soon as they change and into the save, and every map of the game shows them.

| Kind | Icon | For |
|---|---|---|
| `pin` | flag | the player's own marks (the default) |
| `boss` | skull | a boss room |
| `locked_door` | padlock | a door that needs something |
| `key` | key | a key, or any item to fetch |
| `quest` | star | a quest's target |
| `danger` | warning sign | spikes, a hard enemy |
| `treasure` | gem | a chest, loot |
| `note` | dot | anything else |

```gdscript
game.mark_boss_room("Crypt_01", "", "It guards the old lift.")       # titled by the room's boss
game.mark_locked_door("Garden_02", "right1")                         # "Needs Crypt Key and Dash"
game.mark_key(key_node, "Crypt key", "Under the old roots.")
game.mark_quest_target(elder, "The elder", "Bring him the moss lantern.")
game.mark_quest_target("Crypt_01", "The lift", "Ride it down.")      # the quest's target moves on
game.add_map_marker(Vector2(4200, 900), "danger", "Thorns", "Mind your step.",
		{"color": Color.ORANGE, "icon": "cross"})                       # a look of its own
game.add_map_pin(game.player.global_position)                        # the player's own: "pin_1"
game.remove_map_pin("door_Garden_02_right1")                         # the door opened
game.clear_map_pins("pin")                                           # all the player's own
```

`add_map_marker(where, kind, title, description, options)` takes a world position, a node (where it is) or a room id (its middle, on its layer); `options` has `id` (a marker of that id moves: a quest's target), `layer`, `color` and `icon` (an icon name, a texture, or a texture's path). `mark_boss_room` titles the marker with the room's boss (its `boss` on the map) and `mark_locked_door` describes what the gate's `requires` asks for (`describe_requires()`); their ids are `boss_<room>` and `door_<room>_<gate>`. Your own kinds join every map: `MDSWorldMapView.define_marker_kind("shop", Color.GOLD, "gem", "Shop")`, or with a texture as its icon (icons: `flag`, `skull`, `lock`, `key`, `star`, `warning`, `gem`, `dot`, `door`, `cross`). `map_pins` holds them all (id -> {position (world px), layer, kind, label, description, color, icon}), `get_map_marker(id)` reads one, and `map_pin_added` / `map_pin_removed` tell when they change. **The player's own pins:** on the Gameplay Kit's pause menu map (Tab, or Back on a gamepad), a click on the map opens a box to write a pin there: a **Title**, a **Description** and a kind (pin, note, danger, treasure, key, quest). **OK** (or Enter in the title) puts it, **Cancel** (or Esc, B) doesn't. **Pin where I am** opens the same box for where the player stands (a gamepad's way). A click on one of the player's own pins opens it to be changed, or taken away with **Remove**; the game's markers (a boss room, a quest's target) only show their description. The box is an `MDSMapPinEditor` (`kinds` lists the kinds offered), and a menu of your own can use it too. The player's pins carry `player: true` (`add_map_marker(..., {"player": true})`, `pin_player_position()`, `is_player_marker()`). A map of your own takes clicks the same way with `pins_editable`: it emits `pin_requested(world_pos, layer)` and `pin_clicked(id)`, and `marker_focused(id)` as a marker is pointed at (`show_marker_info` shows its description; `focus_pin(id)` points at one). A map used without a game has its own markers (`set_pin(id, pos, layer, kind, title, description)`, `set_marker()`, `remove_pin()`, `clear_pins()`), saved with it.

**Zooming the map:** the pause menu's map zooms and moves while the game is paused on it (`zoomable`). The mouse wheel zooms around the point under the mouse, and `map_zoom_in` / `map_zoom_out` (RT / LT, = / -) zoom too, in up to `max_zoom` (8 times the whole map) and out down to `min_zoom` (a quarter of it: the whole map small in the middle, the markers' titles hidden but the one pointed at). A drag, or `map_pan_*` (the right stick, I J K L, at `pan_speed`), moves the map; it never leaves the rooms. The map opens on the player at the zoom it was left at. Pins, benches, check marks and the player's pin keep their size, and a click puts a pin where it points at any zoom (a drag puts none). In code: `set_zoom(value, at)`, `pan_by(px)`, `center_on(world_pos)`, `reset_view()`, `zoom`.

```gdscript
# A title screen: continue, or start over.
if game.has_save_game():
    game.load_game()
else:
    game.new_game()
# The player died: back to the last bench.
await game.return_to_save_point()
```

#### Camera for irregular rooms: MDSRoomCamera

**`MDSRoomCamera`** keeps the camera inside rooms of any shape. It drives a plain `Camera2D`, or [Phantom Camera](https://github.com/ramokz/phantom-camera)'s `PhantomCamera2D` when that addon is installed and enabled.

- **Camera zones.**
  - An irregular room (L, T, U...) is split into its largest rectangles.
  - The camera is limited to the zone the player is in, so it never shows the rock in the room's notches. When the player moves into another zone, the camera glides over, like Hollow Knight's camera locks.
  - A zone smaller than the screen grows to screen size, staying inside the room.
  - A margin (`zone_hysteresis`) stops flicker where zones overlap.
- **Room transitions** (`room_transition`):
  - **Fade** to black.
  - **Cut:** instant.
  - **Slide:** the view pans from the old room to the new one while the player waits, like classic Metroid.
  - **Blend:** the limits glide over while the player keeps moving. Seamless rooms always blend.
  - During a slide or blend, the old room stays visible, but inert, until the camera arrives.
- **Backends** (`backend`):
  - **Camera2D:** MDS animates the camera's limits itself.
  - **PhantomCamera2D:** one PhantomCamera2D per zone. The active zone gets the priority and Phantom Camera's host tweens between them. A `PhantomCameraHost` is added under the Camera2D if it's missing.
  - **Auto:** picks Phantom Camera when it's available.
- **Configuring it:**
  - Set the exports on the node: zoom, follow smoothing and offset, zone glide time and easing, transition time and easing, Phantom follow mode and priority.
  - Or use **Scenes > World settings > Camera** in the panel. With `use_world_settings` on (the default), those values override the exports, so the whole team shares one camera setup through the world file.
- `zone_changed(zone)` is emitted when the camera switches zones; `get_active_pcam()` returns the active PhantomCamera2D.
- **Camera motion** (`transition_style`, also in **World settings > Camera**): *Glide*, or *Cut, never glide*. With Cut, zone changes, room slides and blends, follow smoothing and the director's moves all cut. A camera that eases late makes the parallax and the backdrop late too.
- **Zoom between rooms** (`auto_zoom`, also in **World settings > Camera > Auto zoom**). Like a PhantomCamera2D per room, the zoom can change from room to room and from zone to zone:
  - **Off:** always `zoom`.
  - **Per room:** each room's own zoom (**Inspect tab > Camera zoom**, the room value `camera_zoom`), else `zoom`.
  - **Fit:** the zoom that fills the screen with the zone the player is in: farther out in big rooms and zones, closer in small ones. `zoom_factor` scales it (above 1 closer), and `min_zoom` and `max_zoom` bound it. A room's own zoom still wins.
  - **Zoom changes** (`zoom_tween`): *Glide* or *Snap*. The zoom glides with slides, blends and zone changes, and over `zoom_time` (with `zoom_trans` and `zoom_ease`) after a cut or a fade. Changes smaller than `zoom_tween_threshold` (3%) snap. While zooming out, the limits grow with the view, so the camera stays centred.
  - With Phantom Camera, each zone's PhantomCamera2D gets its zoom, and the host tweens it with the camera.
  - The camera director punches in and pulls out from the room's zoom (`rest_zoom()`).

#### Framing fights: MDSCameraDirector

**`MDSCameraDirector`** borrows the room camera for a moment when a fight needs framing, then gives it back exactly where the room's camera would be, so nothing jumps. Add it as a child of the `MDSRoomCamera` (generated game scenes have one), or call `room_camera.get_director()`.

- `frame_threat(node, seconds)`: pull out until the player and a threat off screen are both in view. Ignored when the threat is on screen.
- `reveal(rect, seconds)`: pull out to show an area, such as a boss's whole arena for an attack that covers it.
- `punch_in(amount, seconds, around)`: a short push in, `amount` times closer, between the player and `around`.
- `focus_on(node, zoom, seconds, time_scale)`: hold on a node (a death, a finishing blow) at `zoom` times the room's zoom, with the game slowed to `time_scale` meanwhile.
- `release()` lets go early, gliding back; `cancel()` gives the camera back at once (a room change does this).
- `started(kind)` and `released` are emitted; `is_overriding()` and `current_kind()` tell you what it's doing.

Rules:

- **Priority:** a focus beats a threat or a reveal, which beat a punch.
- **Inside the room:** a pull-out never shows anything outside the room's shape. In an L- or T-shaped room, one that would show a notch is brought back in until it doesn't. Views at the room's zoom or closer stay inside a camera zone, and the player (or what a focus is on) always stays in view.
- **Limits:** `min_zoom` (default 0.6) is the farthest a pull-out goes, as a share of the room camera's zoom. Nothing is framed for less than `min_hold` seconds.
- **Timing:** zoom and position glide (`glide`), in real time, so they also run while the game is slowed down.
- **Backends:** with Camera2D the director moves the camera itself; with Phantom Camera it takes over through a PhantomCamera2D of its own with the highest priority, and hands back with a cut.
- **Automatic mode** (`automatic`): it watches `watch_group` (`enemy`) a few times a second and frames the nearest enemy that is off screen, within `engage_range`, and after the player. An enemy is after the player when its `is_attacking` is true, when its `state` or `current_state` enum value isn't one of `quiet_states` (idle, patrol...), or when it closed in since the last look. Dead ones (`health <= 0`) are ignored.

```gdscript
func _on_boss_wind_up(boss: Node2D) -> void:
    room_camera.get_director().reveal(arena_rect, 1.5)

func _on_boss_defeated(boss: Node2D) -> void:
    room_camera.get_director().focus_on(boss, 1.6, 1.2, 0.3)
```

```gdscript
extends MDSWorldGame

func _ready() -> void:
    super()
    room_changed.connect(func(_from, to): print("Entered ", get_room_name(to)))
    area_changed.connect(func(_from, area): show_area_title(area))
    transition_blocked.connect(func(_t, missing): show_hint("Needs " + ", ".join(missing)))

func _on_dash_pickup_collected(pickup: Node) -> void:
    grant_ability("dash")
    store_object(pickup)            # stays collected after leaving the room and in saves
```

#### 2.5D: MDSDepth25D

**`MDSDepth25D`** makes flat rooms read as solid using only their own 2D art. Add one to a room scene, or tick **World settings > 2.5D** and `MDSWorldGame` adds one to every room it loads. The `depth_25d` export on the game overrides that per game: World setting, On or Off. Every frame it reads where the camera looks and fakes depth around that point:

- **Extruded terrain:** every wall, floor and platform gets the side faces of a solid block, running back toward the vanishing point in the middle of the view, so they swing as the camera moves. It extrudes:
  - solid freeform shapes with the Terrain or Platform role (never decorations, nor background or foreground shapes);
  - the collision of tile layers, as merged blocks;
  - the collision of static bodies.
- **Tilted floors:** the tops of floors and ledges become planes receding into the screen, paved in perspective.
- **Light:** faces are lit from the key light and fall off with distance from the player. The view darkens away from the player and toward its edges.
- **Shadows:** bodies in `shadow_groups` (`player`, `enemy`) cast soft shadows on the ground under them that spread and fade as they rise.

![2.5D in the Sunken Gardens demo](docs/depth_25d.png)

It is drawing only: nothing collides differently.

- **Colors** come from the freeform styles: the average of their fill and top textures, or their colors. Set `depth_side_color` and `depth_top_color` on a style to choose them, or turn its `extrude` off. Tiles take the average of their tileset's art.
- **Look:** an `MDSDepthStyle` resource sets how far walls reach back (`depth_x`, `depth_y`), the light (direction, reach, darkening, vignette), the shadow strength, and the floor paving and joints. Set it on the node, or as **World settings > 2.5D style**.
- **Inputs:** the view comes from the `MDSRoomCamera` when there is one, else the viewport's camera. The light follows `player` (or the first node in the `player` group).
- **Performance:** outlines are simplified and cached until a shape moves or changes. Faces are only rebuilt when the camera or the light moves, and only for what's on screen; the terrain is looked for again when the room's tree changes. A 2304 x 1296 room with 30 curved shapes builds its faces in under 1 ms per frame.

In the editor, the Room view's **2.5D preview** shows the room as it will look in the game.

#### Light and brightness

Rooms can look dim for two reasons, both of which you can change:

- **The starter tileset is a cave's.** `MDSTilesetFactory` draws it in a palette: `cave` (gray-blue stone in the dark, the default) or `daylight` (brown earth under bright grass, green hills behind). The daylight one is made at `MDSTilesetFactory.DAYLIGHT_PATH`, or anywhere with `get_or_create(path, "daylight")`. Set it as the world's Room tileset.
- **2.5D darkens the view away from the player.** By default it falls to 66% at 900 px, with a vignette: a cave's mood. `MDSDepthStyle.DAYLIGHT` (`addons/MetroidvaniaDeveloperSystem/styles/daylight_depth_style.tres`) barely darkens it, with a faint vignette and soft shadows. Its `light_dark`, `light_inner`, `light_reach`, `vignette` and `shadow_strength` are yours to tune in a copy.

**World settings** has a **Bright daylight** button that sets both. It also has **Brightness**: `MDSWorldGame` draws the rooms that much brighter (1.3) or dimmer (0.8) through a `CanvasModulate`, without touching the HUD or the backdrop. The game's own `brightness` export wins over it (0: the world setting). Dark rooms (`darkness`, **Dark room share**) and their lights are set as before.

**`MDSGate`** is the transition node, the equivalent of Hollow Knight's TransitionPoint. It's an `Area2D` named like its map gate (`left1`, `door1`...); **Write to scene** adds them for you. `MDSWorldGame` handles it automatically. With your own game code, connect `player_entered(transition)`, which carries `{room, gate, scene_path, entry_pos, side, from_room, from_gate}`, or call `MDSWorld.get_cached(path).get_transition(room_id, gate_name)`.

**`MDSWorldMapView`** is an in-game map Control following Hollow Knight's rules: rooms appear once visited, or dimmed once the player owns the map of their area. `MDSWorldGame` updates it for you. On its own:

```gdscript
map_view.world_file = "res://world.mdsworld.json"
map_view.mark_visited(room_id)
map_view.map_area("The Greenhouse")        # when the area map is bought
map_view.set_player(room_id, player.position)
```

#### The distance behind the rooms: MDSBackdrop

An **`MDSBackdrop`** resource (`*.backdrop.tres`) describes everything behind a room: a sky gradient and an ordered list of **`MDSBackdropLayer`** planes, farthest first. Each layer has:

- **Art** (`source`): a texture repeated along the plane, stamps of an `MDSStampSet` category scattered along it (`stamp_density`, `stamp_scale`, `jitter`), or a scene.
- **Depth** (`depth`): 0 stays on screen like the sky, 1 moves with the room, above 1 runs faster than the camera. `scale`, `offset`, `repeat` and `spacing` place the art.
- **Look:** `haze_color` and `haze` (the air between plane and viewer), `tint`, `desaturate`, `alpha`, and `sway` for leaves and hanging things.
- **Foreground:** drawn in front of the room instead of behind it.

Pick one in **World settings > Backdrop** (every room), on an area (**Areas tab > Backdrop**) or on a room (**Inspect tab > Backdrop**); the most specific wins, and you can drag the `.tres` from the FileSystem dock onto the field. `MDSWorldGame` keeps one **`MDSBackdropView`** and swaps the backdrop as the player changes rooms. You can also put an `MDSBackdropView` in a room scene yourself.

The view draws the sky and the planes behind the room in a `SubViewport` with a world of its own, at `resolution` (half by default) of the screen, and shows it on a canvas layer far below the room's. So the distance is never drawn into the room's world, costs a quarter of the pixels, and a dark room's darkness doesn't cover it. With `sample_palette` on, the haze takes some of the room's terrain colors. The Sunken Gardens pack ships `garden.backdrop.tres`, a four-layer garden distance made only of resources.

#### Dark rooms and lights

A room can be dark: a subtractive `DirectionalLight2D` dims the room, and the player, enemies and lanterns carry soft `PointLight2D` lights that carve pools of light out of it, as in Lost in the Sky.

- **`darkness`** on a room (**Inspect tab**) or an area (**Areas tab**): `0` lit, `0.05` to `0.8` dimmed, empty for automatic. A room's own value beats its area's.
- **Automatic:** with **World settings > Dark room share** above 0, that share of the automatic rooms is dimmed by 0.35 to 0.55. The pick comes from the room id, so a room is always the same.
- **Light carriers:** nodes in the groups of **World settings > Light groups** (or the game's `light_groups`, default `player, enemy, lantern`) get an `MDSLight` child, on in dark rooms and off in lit ones. Nodes added later (a spawned enemy) get one too.
- Leaving a dark room restores full light. `room_darkness` off on the game ignores darkness everywhere; `get_darkness(room)` and `darkness` tell your code how dark it is.

#### Area weather

Give an area weather and every room of it gets it as the room loads, sized to the room (and 192 px past it, so the soft edges stay out of sight).

- **Where:**
  - **Areas tab > Weather** for an area;
  - **Inspect tab > Weather** for one room;
  - **World settings > Weather** for every room whose area and room have none.

  The most specific wins, and `none` turns weather off (a room under cover in a stormy area). The **+** menu next to each field picks a preset or adds an effect.
- **How it's written:** a comma-separated list of presets, effects (with settings in parentheses if you like) and scenes:

  ```
  storm
  sandstorm_left
  rain(angle=-20, density=0.8), fog(ground=1, color=#3a4350)
  dust_storm(blows_toward=left, push=200)
  res://weather/karak_gale.tscn
  ```

- **Presets:**
  - `sandstorm`, `sandstorm_left`: a dust storm over a low haze of sand;
  - `storm`: heavy rain, lightning and a dark mist; `drizzle`;
  - `blizzard`, `snowfall`;
  - `volcanic`: embers, ash, heat haze and a red haze; `ashfall`;
  - `cave_mist`: mist along the floor and light shafts; `firefly_grove`; `spore_cavern`;
  - `autumn`, `petals`, `glitter`;
  - after Silksong: `weavenest` (silk in a pale haze), `bilewater` (gnats, drips and a green haze), `wisp_thicket` (wisps in a smoky wood), `deep_docks` (sparks, heat haze and a rusty haze), `wormways` (drips in a damp tunnel).
- **Scenes** of effect nodes give you full control. Effects in them with `fit_room` on are sized to the room; the others stay where you put them.
- The Room view shows the room's weather over it, as a preview that isn't saved into the scene. Its **Layers** list shows and hides the **Background effects** and **Foreground effects** apart (see below).
- **Depth:** an entry's `depth=back` draws it behind the room's tiles, `depth=front` in front of the tiles and stamps (`fog(depth=back), rain`); placed effects have the same **Depth** (Auto, Background, Foreground) in the Effects tool and the Inspector.
- **Only in the cave:** every effect, the weather and the backgrounds draw only in the cave's open air, inside the room's shape and off its Terrain tiles, fading out over a tile at the rock (`MDSCaveMask`). Turn **Clip To Cave** off on an effect to draw it whole, or `clip_effects_to_cave` off on `MDSWorldGame` for all of them.
- The **Issues** tab reports unknown names and missing scenes.

`MDSWorldGame` adds the weather as an `MDSWeather` child of the room; `weather` holds it, and `room_weather` off skips it. In code: `MDSEnvironment.spec_for_room(world, id)`, `MDSEnvironment.build(spec, rect)` and `MDSEnvironment.create("rain", {"angle": "-20"})`.

#### Parallax backgrounds

An **`MDSParallaxBackground`** draws layers behind the room, each moving at its own share of the camera's speed, so the distance has depth. No art is needed: each layer is drawn by a shader. A layer can also be your own picture.

![Parallax presets](docs/parallax_presets.png)

- **Presets:** `dusk_mountains`, `misty_forest`, `ruined_city`, `desert_dunes`, `deep_cavern`, `snowy_peaks`, `volcanic`, `night_sky`, `sunken_garden`, `dusty_wastes`. Pick one in `preset`, then change its layers. `CUSTOM` keeps the layers as they are.
- **Layers** (`MDSParallaxLayer` resources), farthest first:
  - `kind`: sky, mountains, hills, forest, city, ruins, cave, dunes, clouds, fog, stars, or picture;
  - colors: `color`, `color_top` (snow, lit windows, the crest's rim) and `color_bottom` (the haze at its base);
  - placement: `horizon` (a share of the height), `height` and `feature_size`;
  - look: `roughness`, `fill_below`, `haze`, `alpha` and `autoscroll` (drifting clouds);
  - movement: `scroll_scale`. 0 stays on the screen, like the sky; 1 moves with the room. It is usually smaller vertically.
  - variety (pictures): `seed_value` with `vary_flip` (mirrors about half the copies), `vary_gap` (space between copies, up to that share of the width), `vary_height` (moves each copy up or down by up to that many px), `vary_size` (each copy bigger or smaller by up to that share) and `vary_tint` (lighter or darker, warmer or cooler). Each copy is varied at random by the layer's seed: the same seed always gives the same copies, another seed others, so one picture can fill a layer that doesn't look tiled. All 0: every copy as drawn.
  - blend: `blend_add` adds the layer's light to what is behind it instead of covering it (glows, light shafts, fog that brightens); black stays see-through.
- **Pictures:** drop an image from the FileSystem dock on a parallax background in the Room view (**Effects** tool), or call `add_picture(texture)`. It becomes the nearest layer, its bottom edge on the horizon, repeated sideways. Turn `repeat_x` off to draw it once; `center_picture` then puts its middle on the background's middle (with the camera there) instead of its left edge on x = 0.
- **From a folder of numbered pictures:** name the pictures by numbers (`1.png`, `2.png` ... `44.png`, or with a name before the number, like `par_01.png`; PNG, WebP, JPG, SVG, TGA or BMP) and pick the folder with **Import parallax folder...** (Room view, **Effects** tool), **Import as parallax background...** (right-click the folder in the FileSystem dock) or **Import numbered folder...** in a Parallax field's **+** menu. Each picture becomes a layer:
  - **Order:** numbers sort as numbers (2 before 10), and 1 is the farthest. Files not named by a number (alone or at the end, after a name without digits) are left out, and two files of one number (`1.png`, `01.png`) keep the first and say so. Array order is the drawing order, so the nearest draws in front.
  - **Depth:** with *n* pictures, picture *i* (0 the farthest) scrolls sideways by `far + (near - far) * t^curve`, `t = i / (n - 1)`, and up and down by **Up-down share** times that (**Same up and down** makes it 1: scroll y = scroll x, as in a real 3D scene; many games move layers less up and down). The defaults are far 0.02, near 0.6, curve 1.6 and share 0.5: a curve above 1 keeps the far layers close together and spreads the near ones out, which reads as depth with many layers; 1 spaces them evenly. Behind the room the scroll stays from 0 (still, like a sky) to 1 (with the room).
  - **Each layer:** kind picture, untinted, standing on the bottom edge (`horizon` 1), no `fill_below`, no haze, no drift, repeated sideways, `picture_scale` so it is as tall as the game's screen, named by its number, with a seed of its own (from its number, so importing again gives the same seeds) and no variety. **Add a sky behind** (on by default) puts a sky first in picture 1's top and bottom colors, so a taller view never shows a gap.
  - **Additive:** tick the layers that should use `blend_add` in the list, or type their numbers (`3-5, 40`); **All**, **None**, **Selected** and **Invert** help.
  - **In front:** tick the pictures drawn in front of the room and the player (leaves, rocks or pillars close to the camera), or type their numbers (`43-44`); **Last** picks the nearest picture. They become the background's `foreground_layers` (its `foreground` set to `CUSTOM`), standing on the room's bottom edge, and scroll faster than the room: from the **In front of the room** row's **Farthest scroll** (default 1.15) to its **Nearest scroll** (default 1.5), 1 to 4, along its own **Curve**, and up and down by `1 + (x - 1) * share`. The pictures left behind the room spread over the **Behind the room** row's scroll as before. The sky takes the colors of the farthest picture behind the room.
  - **Any room size:** the background has `horizon_from_view` on, so each layer's `horizon` is a share of the view with the camera on the room's floor (as low as it goes): with the player there every layer, behind the room or in front, stands where it was drawn, however tall the room. Pictures repeat sideways for any width. A background dropped on a room is fitted to it again when the room opens in the Room view and when the game loads it, so a room resized later is still covered.
  - **Layer settings file:** a `parallax.json` in the folder (the tester's **Save settings** writes it) keeps each picture's layer settings by its number, every value but the picture, and whether it is in front of the room, plus the sky's and **Fit room height**. The import uses it while **Use the folder's parallax.json** is ticked; pictures it does not list get the dialog's settings, and **Copy from**, when ticked, comes after it. Only files with `"format": "mds_parallax"` are read; any other `parallax.json` is ignored, and never replaced.
  - **Edit layers... (before it is made):** opens the layer editor, the Parallax tester's window on the layers not saved yet: every control of the tester, a live preview, and every property of the layers. **Create** then makes the background (hidden layers too); closing it and pressing **Edit layers...** again goes on where you left, unless the dialog's settings changed.
  - **Copy layer settings (optional):** tick **Copy from** and pick another parallax background scene (**Pick...**, or **Imported** for the ones imported before). Each new layer then takes that background's layer settings, layer for layer: scroll, horizon, picture scale, alpha, tint, haze, drift, repeat, centring, additive, seed and picture variety, and whether it is behind or in front of the room, plus the background's **Fit room height**. Each layer keeps its own picture. It works when both have as many layers, or as many pictures when only one of them has a sky; the hint under it says whether they match, and Import refuses when they don't. Unticked, the layers get the settings above.
  - **Saved** as a scene (default `<folder>/<folder>_parallax.tscn`), optionally made the Parallax of the open room, its area or the whole world. It is listed in the Room view's **Effects** dropdown under **Parallax backgrounds** (with the Painted Parallax pack's): drag it onto a room, or click it and then the room, and a copy with its own layers covers the room (Ctrl+Z takes it out). Right-click it there to test it, find it in the FileSystem, or take it off the list (kept in the project setting `metroidvania_developer_system/parallax/backgrounds`).
  - In code: `MDSParallaxImport.numbered_images(dir)`, `MDSParallaxImport.build(files, options)` and `MDSParallaxImport.save(bg, path)`.
  - **Collision on layers (terrain):** in the Parallax tester (or **Edit layers...**), select one or more layers, press **Draw collision** and click points around the ground in the preview; click the first point, double-click or press Enter to close it. Backspace takes a point back and Esc drops the outline; drag a point to move it, click inside an outline to select it, Delete removes it, **Clear** removes the selected layers'. **Solid on/off** makes the selected outline (or, with none selected, every outline of the selected layers) solid to the player (green) or not collide at all (grey, dashed); **One-way on/off** makes it a ledge jumped up through (orange) or solid again. It is kept with the layer (`collision_modes`), so it holds in a room and as a Parallax. The outlines are kept in the layers (`MDSParallaxLayer.collision`) and in `parallax.json`, follow the picture and repeat with it. Placing the background in a room makes them its terrain: Freeform shapes that draw nothing (undone, changed by the tester's Save, and removed with the background). Used as an area's, room's or world's Parallax, the layers are solid in the game instead (`layers_solid`); Check room does not see those. Terrain does not scroll, so with **Moves with the room** ticked the layers drawn on get scroll 1 and no drift; unticked, a layer keeps its scroll and is over its terrain only with the camera in the room's middle.
- **Parallax tester:** opens after an import, from **Test parallax...** in the Room view (the selected background, or a scene you pick), or by right-clicking a background scene in the FileSystem dock. A live preview shows the background through a simulated camera: **Still**, **Pan left-right**, **Pan up-down**, **Circle** or **Figure 8**, with its speed and range, or left-drag in the preview to move it by hand. The wheel zooms at the mouse and the right or middle button drags the view, as in the Room view; neither moves the camera or the layers. It opens with all the layers in view, their middle in the middle (**Fit** does it again); the thin outlines are the room and the game's screen. **Room** sets the size of the room it is tried in (a room's own size when opened on its background; **Screen** for the screen's). **Centre** stops the camera in the room's middle with every layer shown where it was drawn, the middle of the layers in the middle of the view, at zoom 1; **Floor** stops it on the room's floor. **Fit room height** turns `horizon_from_view` on or off. **Up-down = sideways** sets every layer's up-and-down scroll to its sideways one (undoable) and, while ticked, keeps them the same as either is changed; unticked they are set apart. **3D** shows the layers as cards in 3D, each as far away as its scroll stands for (`play / scroll`: the room at 1, nearer layers in front, a still sky farthest); from the front they line up into the 2D picture. Drag to turn the view round, the wheel goes nearer or farther, **Play** swings it slowly from side to side, and **Centre** turns it back to the front. The list beside it shows each layer (its number, picture, scroll, and Additive and Repeat ticks). Select several (click, Shift+click, Ctrl+click, **All**, **Invert**, or numbers like `1-10, 40`) and change them together: scroll sideways or up and down, up-down share, horizon, picture scale, alpha, tint, haze, drift, repeat, centre picture, additive, fill below, hang, height, seed or picture variety (Vary: flip, gap, height, size, tint), set to a value, added to or multiplied by it (on/off settings are set Off or On). With nothing selected, **Apply** changes every layer. **Properties of the selected layers** has every property of `MDSParallaxLayer` and **In Front**, changing the preview at once (a `*` marks one the selected layers differ in). **Show**, **Hide**, **Show all** and **Select shown** say which layers the preview shows, to edit them apart. The **Seed** column shows each layer's seed and takes a new one typed in; **New seeds** gives the selected layers (all when none is selected) random seeds, so their variety is drawn again. **Save settings** keeps every layer's settings in a `parallax.json` beside the pictures, for importing that folder again. **Spread depth** lays the selected layers' scroll from Far to Near along a curve again. **Solo** shows only the selected layers, and the **Show** tick hides one in the preview only. **Undo** (Ctrl+Z) takes back a change. The tester works on a copy: **Save** writes it to the scene (or to the room's background, undoable in the Room view), and **Revert** starts again from it.
- **For AI tools:** `mds_parallax_import` makes the scene from a folder (`foreground: [numbers]`, `fg_far`, `fg_near`, `fg_curve` for the pictures in front) and can copy another background's layer values (`copy_from`) and uses the folder's `parallax.json` (`use_settings: false` to leave it) and `mds_parallax_edit` changes many layers of one at once (see [MCP server](#mcp-server-letting-ai-tools-build-with-mds)).
- **In the Room view's layers**, an imported background's layers behind the room follow **Parallax background** and its layers in front (`foreground_layers`) **Parallax foreground**, whether it was dropped on the room or set in a Parallax field.
- **Foreground** (`foreground`): layers in front of the room and the player that move faster than the room as the camera moves, so they pass close to the camera. The presets are `foliage` (leaves along the bottom edge and hanging from the top one), `cave_rocks`, `ruins` (pillars and broken arches) and `mist` (a low band of fog). They are kept in `foreground_layers`, and `CUSTOM` keeps your own. A layer's `scroll_scale` above 1 puts it in front, its `horizon` is a share of the room's height (1: the bottom edge), and `hang` hangs it down from its line. Foreground layers draw at `z_index` 60 and up, over the room's foreground tiles, shapes and stamps. In the editor they are see-through, so the room under them can still be painted. In a Parallax field write `parallax(preset=misty_forest, foreground=foliage)`, or `parallax(preset=none, foreground=mist)` for a foreground alone. The field's **+** menu has them under **In front of the room**.
- **In the game** it covers the whole view and follows the camera (`follow_camera`), its layers scrolling by their `scroll_scale`. In the editor it covers its rectangle; pan the Room view to see the layers move. With `follow_camera` off it is a picture on its rectangle, fixed in the world: the camera moves nothing. It draws at `z_index` -100, behind the room's tiles.

Use one three ways:

- **Per area:** set **Areas tab > Parallax** (the **+** menu picks a preset), **Inspect tab > Parallax** for one room, or **World settings > Parallax** for every room. The most specific wins, and `none` turns it off. A value is a preset id, a `.tscn` holding an `MDSParallaxBackground` with your layers, or a spec like `parallax(preset=volcanic, seed_value=4)`.
- **As a node:** Add Child Node > `MDSParallaxBackground`.
- **By drag and drop:** drag it from the Room view's Effects list onto the room.

`MDSWorldGame` adds the room's background as it loads (`parallax` holds it; `room_parallax` off skips it). The Room view shows it behind the room (the **Parallax background** and **Parallax foreground** layers). The Issues tab reports unknown presets and missing scenes. In code: `MDSEnvironment.parallax_for_room(world, id)` and `MDSEnvironment.build_parallax("misty_forest", rect)`.

#### Animated backgrounds

The other kind of background: an **`MDSAnimatedBackground`** fills the distance with something soft and out of focus that moves, drawn by one shader, as if far behind the room and seen through a lens. Twenty styles:

![Animated backgrounds](docs/animated_backgrounds.png)

| Style | What it shows |
|---|---|
| `bokeh` | Out-of-focus lights drifting at three depths, like a city or lanterns seen through a lens |
| `aurora` | Curtains of green and violet light waving over a starry night |
| `nebula` | Slowly turning clouds of cosmic gas, soft stars twinkling |
| `molten_blobs` | Big soft blobs of molten color merging and parting, like a lava lamp |
| `deep_water` | Soft caustics, light rays from the surface, bubbles rising |
| `ember_glow` | A dark red heat glowing from below, smoke, blurred embers rising |
| `storm_clouds` | Dark clouds rolling, lightning flashing behind them, a veil of rain |
| `forest_canopy` | Light through leaves: swaying shadows, sun flecks, soft rays |
| `sunset_haze` | A warm sky, a big soft sun, bands of cloud drifting by |
| `crystal_cave` | Glowing crystal spikes rising from the floor and hanging from the ceiling, sparkles |
| `void_pulse` | Boss: a dark void throbbing, rings rippling out from a glowing core |
| `blood_moon` | Boss: a huge blood-red moon, red mist drifting across it |
| `arcane_vortex` | Boss: a spiral of arcane light turning around a bright eye |
| `frozen_night` | A cold night, snowflakes falling out of focus, near ones large and soft |
| `spore_drift` | A teal haze, bioluminescent spores wandering |
| `infection` | Boss: glowing orange veins pulsing through the dark, motes drifting up |
| `starfield` | Stars at several depths drifting slowly, a faint haze |
| `holy_light` | Boss or shrine: golden rays falling from above, dust shining in them |
| `toxic_swamp` | A green murk swirling, bubbles rising, a sickly glow |
| `picture` | Your own picture, blurred out of focus, drifting and breathing slowly |

- **Style** (`style`): picking one gives the background its colors and pace. Change them after: `color_a` (the deep, the bottom of the sky), `color_b` (the top), `color_c` (the lights) and `color_d` (the accent).
- **Look:** `blur` (0 sharp, 1 very soft: lights become wide discs, clouds lose their fine detail), `speed`, `feature_scale`, `density` (how many lights, motes or stars), `brightness`, `vignette` and `grain` (it also hides banding in the soft gradients).
- **For boss rooms:** `pulse` makes it throb like a heartbeat, `pulse_rate` beats a second. The boss styles throb already.
- **Your picture:** style `picture` shows `picture` blurred by `blur`, tinted by `color_c` and hazed by `color_d` (its alpha is how much). Drop an image from the FileSystem dock on an animated background in the Room view (**Effects** tool) to do it in one go.
- **In the game** it covers the whole view and follows the camera (`follow_camera`), moving a little with it (`scroll_scale`: 0 stays on the screen, 1 is fixed in the world, whatever the view's size and the camera's zoom). Its features keep their size on the screen whatever the camera's zoom. In the editor it covers its rectangle.
- **`follow_camera` off:** it lies on its rectangle, fixed in the world, and the camera moves nothing in it (`scroll_scale` then does nothing). Its features are sized in screens of the game's height (`display/window/size/viewport_height`).
- **With a parallax background:** both can be behind a room. The animated one is the farthest (`z_index` -110), and the parallax layers are drawn over it (-100). A parallax with a sky layer hides it, so take the sky out of the parallax (`CUSTOM` preset) to see silhouettes against an aurora, say.

Set one for:

- **An area:** **Areas tab > Animated bg** (the **+** menu picks a style; boss styles are listed apart).
- **The area's boss rooms:** **Areas tab > Boss room bg**. A boss room is a room of type `boss` or `mini_boss`, or one with a boss named in the Inspect tab.
- **One room:** **Inspect tab > Animated bg**, for any room, boss rooms included. `none` turns it off there.
- **Every room**, or **every boss room:** **World settings > Animated bg** and **Boss rooms bg**.

The most specific wins: the room's own, then (for a boss room) its area's boss room background and the world's boss rooms one, then its area's, then the world's. A value is a style id (`aurora`), a style with settings (`aurora(blur=0.8, speed=0.5)`), a `.tscn` holding an `MDSAnimatedBackground`, or a spec like `animated_background(style=nebula, density=0.8)`. It can also be added as a node (Add Child Node > `MDSAnimatedBackground`) or dragged from the Room view's Effects list.

`MDSWorldGame` adds the room's animated background as it loads (`background` holds it; `room_background` off skips it). The Room view shows it behind the room (the **Parallax background** layer), and the Issues tab reports unknown styles and missing scenes. In code: `MDSEnvironment.background_for_room(world, id)`, `MDSEnvironment.is_boss_room(world, id)` and `MDSEnvironment.build_background("blood_moon", rect)`.

#### Creature backgrounds

An **`MDSCreatures`** fills the background with living things, made for boss rooms. Each background has one kind of creature, many of them, drawn soft and out of focus. Each one glows and carries its own light, which lights the place it lives in as it moves: the honeycomb behind the bees, the rock behind the spiders, the water around the jellyfish.

![Creature backgrounds](docs/creature_backgrounds.png)

| Creature | How they move | Where they live |
|---|---|---|
| `bees` | swarming around drifting centres, glowing stripes | a hive (honeycomb) |
| `wasps` | swarming; they close in on a busy player | a hive |
| `lumaflies` | drifting, lanterns blinking | a night forest |
| `moths` | fluttering; they come to a player standing still, like to a flame | a night forest |
| `butterflies` | fluttering, glowing wing edges; they scatter from the player | a marsh |
| `dragonflies` | hovering, then darting off | a marsh |
| `songbirds` | a flock wheeling together (small birds) | a dusk sky |
| `crows` | circling slowly, flapping then gliding, red eyes | a grey sky |
| `bats` | flitting erratically, glowing eyes | a cave |
| `firebirds` | sweeping in a flock, trailing flame | a red sky |
| `spiders` | some lowering themselves on silk, some crawling; they climb away when it gets busy | webbed rock |
| `beetles` | crawling, resting, running from the player | a cave |
| `centipedes` | winding, segments glowing | the earth |
| `snails` | gliding, leaving glowing trails; they stop when it gets busy | a cave |
| `crabs` | scuttling sideways on the seabed | deep water |
| `jellyfish` | pulsing upward, drifting down | deep water |
| `glowfish` | a school turning together, splitting around the player | deep water |
| `eels` | winding slowly | deep water |
| `owls` | on their perches, heads turning to follow the player, blinking | a night forest |
| `worms` | rising out of the earth in arcs and diving back | the earth |

They react to the player (the nodes of `affect_groups`):

- **Activity:** the faster the player moves, the more stirred up they get (`activity`, 0 to 1). They move faster, and each kind reacts in its own way (see the table). `reactivity` sets how much they care.
- **Jolts:** a sudden jump, dash or hit startles them. From code, `startle(at, strength)` scatters them from a point (a boss's slam), and `excitement` keeps them stirred (a second phase).
- **Together or each on its own** (`movement`): the kinds that live together can move as one or go their own ways. These are bees, wasps and lumaflies (a swarm), small birds and firebirds (a flock), glowfish (a school) and crows (circling).
  - **Swarm** (the default) keeps them together.
  - **Individual**: every one wanders to places of its own, in its own direction and at its own pace. Each turns at its own rate, finds somewhere new when it gets there or after a while, and keeps away from the player (stirred-up wasps come at it). They stay on the screen and flap or swim as their kind does.
  - The other kinds already go their own ways and aren't changed.
  - The Animated bg fields' **+** menu has **Each on its own (not as a swarm)**: it writes `bees(movement=individual)`. In code, `is_individual()` says whether they do now.
- **Light:** those near the player on screen glow brighter (`proximity_glow`).

**They never touch the fight.** Nothing in the background collides, pushes or hurts.

In a world, their light takes the area's color (`area_tint`): `MDSWorldGame` and the Room view set `area_color` from the room's area.

Settings:

- **Creature:** `creature` (picking one gives it its look), `count` (up to 32), `creature_size` and `speed`.
- **Look:** `glow_color` and `body_color`.
- **Habitat:** `habitat` and its colors `back_color_a` and `back_color_b`; `backdrop` (0 draws only the creatures, over another background).
- **Light and focus:** `light_radius`, `light_strength`, `ambient` and `blur`.
- **The camera:** with `follow_camera` on (the default) they live on the screen, wherever the camera goes, moving with the room as `scroll_scale` says, and in the game they cover the whole view. Off, they live in the effect's rectangle, spread all over it and fixed in the world: the camera moves nothing, whatever `scroll_scale` says. Their size is then in screens of the game's height, so a tall boss room doesn't make them bigger.

Set them where you set an animated background: **Areas tab > Boss room bg**, **World settings > Boss rooms bg**, or **Animated bg** for an area or a room. The **+** menu lists them under *Creatures (boss rooms)*.

A value can be a creature (`bats`), a creature with settings (`owls(count=3)`), or a style and a creature (`blood_moon, bats`). With a style, they draw no habitat of their own, so the style shows behind them. In code: `MDSEnvironment.build_background("void_pulse, spiders", rect)`.

#### Machinery backgrounds

An **`MDSMachineryBackground`** puts giant machinery far behind the room, soft and out of focus. Each background has one kind of machine, several of them at different depths:
- **Gothic:** twenty kinds for Castlevania-style castles: giant wheels, clockwork, clock faces, pendulums, bells...
- **Sci-fi:** twenty kinds for Metroid-style stations: turbines, reactor cores, gyro rings, pistons, specimen tanks...

They turn, swing, pump, flicker and glow **by time alone**, and they are **fixed in the world**. Each machine has its own place in the room, so the camera pans over them as over the room's own scenery. Nothing the player or any character does moves them, and by default the camera doesn't either: they don't follow the screen. Each is drawn by a shader: `machinery_gothic.gdshader` or `machinery_scifi.gdshader`, sharing `machinery.gdshaderinc`.

![Gothic machinery backgrounds](docs/machinery_gothic.png)

| Machine | What moves | Where they are |
|---|---|---|
| `giant_wheels` | Huge spoked wheels with paddles round their rims, turning slowly | spread about |
| `clockwork` | Toothed cogwheels with windows cut in them, turning both ways: a clock tower's works | spread about |
| `clock_faces` | Clock faces lit from behind, their hands going round | one big one in front |
| `pendulums` | Pendulums swinging from above, with a bob or a blade | hanging from the top |
| `bells` | Great bells swinging in their yokes on long ropes, their clappers swinging after them | hanging low |
| `chandeliers` | Chandeliers swaying on their chains, their candles flickering | hanging low |
| `rose_windows` | Stone tracery, the stained glass glowing and shimmering in two colors | one big one in front |
| `hanging_chains` | Chains swaying from above, hooks at their ends | hanging from the top |
| `candelabra` | Candelabra on the floor, their candles flickering | standing on the bottom |
| `winches` | Spoked wheels turning drums, chains winding up | spread about |
| `spiked_rollers` | Spiked rollers turning on their beams | spread about |
| `hourglasses` | Hourglasses running out, then turned over | spread about |
| `organ_pipes` | Organ pipes, sound pulsing up them | standing on the bottom |
| `banners` | Banners waving from their rods, tattered at the bottom, a crest on each | hanging from the top |
| `astrolabes` | Nested rings turning about a glowing core | one big one in front |
| `torches` | Wall torches, their flames flickering | spread about |
| `windmills` | Windmills on their towers, latticed sails turning, a lit window | standing on the bottom |
| `swinging_axes` | Great axe blades swinging from above | hanging from the top |
| `saw_blades` | Saw blades spinning fast, sliding along their slots | spread about |
| `castle_spires` | Towers and pointed roofs, lit windows flickering, a flag flying | standing on the bottom |

![Sci-fi machinery backgrounds](docs/machinery_scifi.png)

| Machine | What moves | Where they are |
|---|---|---|
| `turbines` | Turbines spinning in their housings, hubs glowing | spread about |
| `reactor_cores` | Cores pulsing inside counter-turning shield rings, energy arcing off them | one big one in front |
| `gyro_rings` | Rings turning about each other round a glowing orb, light running along them | one big one in front |
| `pistons` | Hydraulic pistons pumping, venting at the bottom of their stroke | standing on the bottom |
| `energy_conduits` | Pipes, flat or upright, pulses of energy racing along them | spread about |
| `radar_dishes` | Dishes turning on their masts, feed lights blinking | standing on the bottom |
| `holograms` | Worlds turning above their projectors, scanlines rolling | standing on the bottom |
| `ringed_planets` | Ringed planets through the station's windows, bands drifting, moons going round | one big one in front |
| `robot_arms` | Arms reaching and turning, claws opening and closing | standing on the bottom |
| `drills` | Giant drills boring down, spirals turning, tips glowing hot | hanging from the top |
| `tesla_coils` | Coils, lightning crackling off their crowns | standing on the bottom |
| `exhaust_fans` | Fans spinning behind their grilles, lit from behind | spread about |
| `bio_pods` | Organic pods breathing, their nuclei pulsing with light | spread about |
| `specimen_tanks` | Glowing fluid, bubbles rising, a creature floating in each | standing on the bottom |
| `data_streams` | Panels, columns of glowing blocks streaming down them | side by side |
| `laser_sweeps` | Emitters sweeping their laser beams back and forth | hanging from the top |
| `warp_portals` | Rings of runes round swirling vortices | one big one in front |
| `crystal_pylons` | Crystals floating and turning over their pedestals | standing on the bottom |
| `press_hammers` | Hammers rising slowly, then slamming down in a flash | standing on the bottom |
| `cargo_lifts` | Cages riding up and down their rails, lamps blinking | side by side |

- **All over the room:** the room is cut into screen-sized cells (about 1152 x 648 px). Each cell gets `count` machines of its own (32 at most in all), so every screen of a big room has its machinery, and the standing ones stand on the room's floor.
- **Layout:** picking a machine gives the background its colors, its number of machines and its layout. Hanging ones hang from the top of the view, bells and chandeliers lower down on ropes running up out of sight. Standing ones stand on its bottom. Clocks, rose windows, reactors and portals have one big one in front, the others smaller and to the sides. The rest are spread about.
- **Depth:** bigger machines are nearer. The far ones fade into the haze (`haze`), and the nearest and farthest are the most out of focus (`blur`).
- **The same every time:** a machine, `count` and `seed_value` always give the same layout. Cogwheels, wheels and turbines turn both ways; clocks always go forward.
- **Settings:**
  - `machine`, `count` (a cell, up to 12), `speed`;
  - colors: `back_top` and `back_bottom` (the backdrop and its haze), `metal_color`, `light_color` (flames, windows, energy) and `accent_color` (bronze, cloth, crystal, a second light);
  - `blur`, `haze`, `brightness`, `vignette`, `grain`;
  - `backdrop` (off: only the machines, over another background);
  - the camera: `scroll_scale` is how much they move with the room as the camera moves. 1, the default, keeps them fixed in the world; less puts them far away, moving slower than the room; 0 keeps them on the screen. `follow_camera` makes the background cover the whole view in the game, wherever the camera goes, and `scroll_scale` moves it then. It is off by default: the background covers its rectangle, fixed in the world, whatever `scroll_scale` says. These work as on animated backgrounds, creatures and parallax backgrounds.
- **Cost:** it is about 2 to 4 ms a frame at 1920 x 1080 on an integrated GPU. Each machine is only drawn inside its own box.

Set them where you set an animated background: the **Animated bg** fields of an area or a room, **Areas tab > Boss room bg** and **World settings**. The **+** menu lists them under *Gothic machinery* and *Sci-fi machinery*. They are also in the Room view's Effects list (**Machinery background**), to place one in a room.

A value can be a machine (`clockwork`), a machine with settings (`turbines(count=8, speed=1.5)`), or a style and a machine (`storm_clouds, castle_spires`, `nebula, ringed_planets`). With a style, the machinery draws no backdrop of its own, so the style shows behind it. In code: `MDSEnvironment.build_background("frozen_night, windmills", rect)`, or `MDSMachineryBackground.new()` and `use_machine("clock_faces")`.

#### Area titles and music

Areas in the world file have presentation fields, set in the **Areas tab**: `title`, `subtitle`, `music` (a stream path), `music_volume_db` and `boss_music`.

- **`MDSAreaTitle`** (a Control in the UI's CanvasLayer) fades the area's title in near the top of the screen when the player enters the area, Silksong-style, with the subtitle under it. `first_visit_only` titles each area once; `shown(area)` is emitted as it starts.
- **`MDSMusic`** loops each area's music and crossfades (`crossfade_time`) when the area changes. Walking between rooms of one area, or into an area with the same music, never restarts it. `play_boss(stream)` starts a fight's music (the area's `boss_music` by default) from silence and is safe to call twice; `end_boss()` crossfades back. It plays on the Music bus (`bus`; Master when the project has no Music bus).

Both find the game by themselves (`MDSWorldGame.instance`); set `game` when you have several.

#### Objectives

Each area can have one objective: `objective` (the text) and `objective_done_when` (what completes it), set in the **Areas tab**:

- `ability:dash`, or just `dash`: the player has the ability or key (`grant_ability`);
- `object:Crypt_01/Chest`: the object is stored (`store_object`);
- `boss:Warden`: the boss is defeated (`defeat_boss`, or `mark_defeated` on a node with `mds_boss_name` metadata);
- empty: your code calls `complete_objective(area)`.

`MDSWorldGame` checks objectives whenever one of these changes and emits `objective_completed(area)`; completed objectives are in the save data. **`MDSObjectiveBanner`** shows the objective when the player arrives in an area where it isn't done, and again, marked done, when it completes. The in-game map (`MDSWorldMapView`) shows the current area's objective too.

In the editor, the **Progress** and **Stats** tabs list every objective with where and in which sphere it can complete. The **Issues** tab flags objectives that can never complete: an ability no room grants, a boss no room has, an object in a room that doesn't exist, or a condition only met in rooms the player can never reach.

#### Doors, barriers, fast travel and cinematics

- **Doors:** `MDSGate.mode = INTERACT` waits for `interact_action` (`ui_up`) while the player stands in the gate, and shows `prompt` ("Up: {to}", with the destination's name). `TOUCH` is the classic transition.
- **Barriers:** an **`MDSGateBarrier`** (a `StaticBody2D` with a collision shape) stands in a doorway while its requirements are missing: the guarded gate's map `requires`, or its own `requires` (`dash`, `object:<id>`, `boss:<name>`). When they're met it opens visibly (its children slide up and fade, or an `AnimationPlayer`'s `open` animation plays, or a plain bar is drawn) and stays open, in saves too. Keys are just abilities or stored objects: there is no separate key system.
- **Fast travel:** map **links** (elevators, stag stations, teleports) are runtime pairs. Tick `link` on an `MDSGate` and it leads to the other end of the link from its room; set each end's gate in the link's row in the **Inspect tab**. With `enforce_requirements` on, a link's `requires` blocks it like a gate's.
- **Cinematics:** `transition_scene` on a gate plays a scene over everything between the rooms. Its root can have a `play(transition)` method (awaited) or a `finished` signal. `play_cinematic(scene)` plays one from your own code.

#### Exploration, defeated enemies and followers

- **Exploration file** (`exploration_file`, `user://mds_exploration.json` by default): visited rooms, the map's reveal, the benches found and the room the player is in are written there as each room is entered, separately from saving, so dying or quitting never forgets the map. `reset_exploration()` forgets it for a new game (`new_game()` does).
- **Defeated enemies:** `mark_defeated(node)` keeps an enemy gone: loading its room again removes it before the room enters the tree, also after saving and loading. A node with `mds_boss_name` metadata also counts its boss as defeated (`is_boss_defeated`). `defeated(id, boss)` is emitted.
- **Followers:** instanced scenes in the `carry_over` group (`carry_over_group`) within `carry_over_distance` of the gate the player leaves through come along: they're re-created just inside the gate the player arrives at, at the same offset along it, and removed from the room they left. They stay where they end up, in saves too.

Save data now also holds area visits, completed objectives, defeated enemies and bosses, and followers that moved.

#### Level overview and room pictures

**`MDSLevelOverview`** pulls the camera back over the level: pictures of the rooms around the live one, each in its real place on the map, while the camera eases back until all of them are on screen. It's made for a death screen like Lost in the Sky's, a level intro or a map preview.

```gdscript
func _on_player_died() -> void:
    await $LevelOverview.show_for(5.0)   # skippable with any key after skip_after (1 s)
    get_tree().reload_current_scene()
```

- `open()` and `close()` show it and take it away; `opened` and `closed` are emitted. `scope` picks the rooms: the current area's, the current layer's or the world's. `pull_time`, `fit` and `margin` shape the pull-back.
- The camera moves through the room camera's director (`frame_world(area, seconds, ease_seconds)`, which sets the room's limits aside), or the game's Camera2D without a room camera. `close()` glides it back to the room.
- Pictures don't receive the live room's lights, so a dark room doesn't darken them.

Building a dozen rooms at the moment the overview opens would stall the game, so the pictures are made ahead of time by **`MDSRoomPictures`**. Add one to the game scene:

- **Cache:** pictures are kept in memory for the session and in `user://mds_room_pictures/`, named after the scene's path and the time it was last saved. An edited room is drawn again; an unchanged one never is.
- **Background work:** when a room loads, the node first reads the pictures already on disk for the rooms in its `scope` (off the main thread, one per frame). Then it draws the missing ones, one room every `bake_gap` seconds, with the scene loaded off the main thread first. It never draws while an overview is open. `bake_started(path)`, `picture_ready(path, texture)` and `all_ready` are emitted.
- **Size:** rooms are drawn at `MDSRoomPictures.bake_scale` (0.35) of their size.
- **What's left out:** a room drawn for a picture is a copy made only to be looked at (`strip_for_preview()`). Nodes in the player, enemy, boss and carry-over groups, cameras, canvas layers and nodes with `mds_preview_skip` metadata are left out, and sounds are silenced. Its root gets `mds_preview` metadata, so your room scripts can skip gameplay setup. Nothing in it runs.
- **Static API:** `picture(path)` (memory only, cheap in any frame), `load_cached(path)`, `bake(host, path, rect)`, `store(path, image)`, `is_stale(path)`, `forget()`, `clear_disk()`.
- **In the editor:** the World map's **View > Scene previews** uses these pictures (the editor and the game share `user://`) and falls back to the live scene for rooms never pictured or changed since.

### Non-linear checks (Issues tab)

On top of the shared progression and design checks:

- rooms without a scene, missing scenes, and scenes used by two rooms;
- unconnected gates, gates pointing to missing rooms or gates, and one-way transitions that aren't marked one-way;
- connected gates that are far apart on the map;
- overlapping rooms;
- scene terrain extending past the room drawn on the map;
- gate nodes in a scene that aren't on the map, and the reverse.

![Progression in non-linear mode](docs/nonlinear_progression.png)

---

## Gameplay Kit

The **Gameplay Kit** (3.4.0) adds the gameplay half of a Metroidvania on top of what MDS already runs: a player with tunable movement and twelve movement and combat abilities, combat components, enemies and bosses, items, currency, equipment and shops, story flags, death and respawn, and the HUD, pause menu, dialogue and options screens. It lives in `addons/MetroidvaniaDeveloperSystem/gameplay/` and plugs into `MDSWorldGame` instead of replacing any of it: rooms, gates, barriers, benches, saving, the map, the camera, music and the editor's analysis are MDS's own, and the kit calls them. There are no autoloads; kit nodes find the game through `MDSWorldGame.instance` and the kit through `MDSGameplay.find(game)`.

```
Game (MDSWorldGame)
├── Gameplay (MDSGameplay)          items, currency, equipment, flags, health and mana; saved in ext.gameplay
├── Player (MDSPlayer)              a CharacterBody2D with components
│   ├── CollisionShape2D, Visual, Camera2D
│   ├── StateMachine (MDSStateMachine): Idle, Run, Jump, Fall, Crouch, WallSlide, WallJump, Dash,
│   │       AirDash, Slide, LedgeGrab, LedgeClimb, Climb, Swim, Glide, Grapple, GroundPound,
│   │       Attack, Hurt, Dead, Rest, Locked
│   ├── Health (MDSHealth), Hurtbox (MDSHurtbox), Knockback (MDSKnockback)
│   ├── Attacks (MDSAttackController), InputBuffer (MDSInputBuffer)
│   └── WallCheckL, WallCheckR, LedgeCheck, CeilingCheck, InteractArea
├── RoomCamera (MDSRoomCamera), Music (MDSMusic), Sfx (MDSSfx)
└── UI
    ├── Map (MDSWorldMapView), AreaTitle, ObjectiveBanner     (MDS's own)
    ├── Hud (MDSHud)                health (masks or a bar), mana, currency, boss bar
    ├── Toast (MDSToast)            "Red Key", "Requires Dash", "Map updated"
    ├── AbilityPopup (MDSAbilityPopup)
    ├── PauseMenu (MDSPauseMenu)    Map (with pins), Inventory, Equipment, Journal, Bestiary, Options, Quit
    ├── DialogueBox (MDSDialogueBox)
    └── ShopScreen (MDSShopScreen)
```

### Quick start

1. Open a world in the MetDevSys tab.
2. **Scenes > Create game scene...** With **Include gameplay kit** on (the default), the scene gets `MDSPlayer` (`gameplay/player/mds_player.tscn`), `MDSGameplay` and the kit's UI, and `enforce_requirements` is turned on. Turn it off for the old placeholder `CharacterBody2D`.
3. Press **F6** in the game scene, or use **Play from here**.

When the plugin starts it adds the input actions and collision layer names the project lacks (it never removes or changes yours):

| Action | Keys | Gamepad |
| --- | --- | --- |
| `move_left` / `move_right` / `move_up` / `move_down` | Arrows, WASD | D-pad, left stick |
| `jump` | Z, Space | A |
| `attack` | X | X |
| `dash` | C | RB |
| `special` (spell) | V | Y |
| `interact` | Up, W | D-pad up |
| `grapple` | F | LB |
| `fly` | G | B |
| `shadow` (leave the shadow, go back to it) | R | LT |
| `time` (slow time) | T | left stick press |
| `throw` (the returning blade) | B | RT |
| `map` / `pause` | Tab / Escape | Back / Start |
| `menu_prev` / `menu_next` (pause menu tabs) | Q / E | LB / RB |
| `map_zoom_in` / `map_zoom_out` (the pause menu's map) | = / - | RT / LT |
| `map_pan_left` / `right` / `up` / `down` (the pause menu's map) | J / L / I / K | right stick |

Collision layers: 1 world, 3 player, 4 enemy, 5 player_hitbox, 6 enemy_hitbox, 7 player_hurtbox, 8 enemy_hurtbox, 9 interact (the numbers are project settings under `metroidvania_developer_system/gameplay/layers/`).

### Player movement and feel

`MDSPlayer` moves by an **`MDSMovementConfig`** resource: run speed and acceleration, gravity and a heavier fall, a jump cut short on release, coyote time (0.10 s), a jump buffer (0.12 s), lighter gravity at the apex, corner correction, wall slide and wall jump, dash, slide, climb, swim, glide, fly, grapple, ground pound, wall run and swing. It walks slopes up to 45°, rides moving platforms and drops through one-way platforms with down + jump. Selecting an `MDSMovementConfig` in the Inspector previews its jump arc (height and distance) beside a 1152 × 648 room.

With `MDSWorldGame` it keeps its velocity through gates, is `Locked` while the game changes rooms (no input, no gravity, velocity untouched), sits on benches (`mds_bench_rest()`) and is healed by them (`heal_full()`). MDS's environment effects hurt it through `mds_environment_hurt()`; lava also sends it back to safe ground.

### Abilities and pickups

Each movement ability is a player state that can only be entered while the game has the ability (`MDSWorldGame.has_ability()`, or equipment worn that lends it). Built in (`gameplay/data/*.tres`): `double_jump`, `wall_jump`, `cling_grip` (jumping into a wall grips it; toward the wall + a jump press jumps up it in a short arc out from the wall and grips again (`cling_hop_arc`), and hops over the top, letting go slides down slowly, down slides fast), `dash`, `air_dash`, `slide` (down + dash), `ledge_grab`, `climb` (`MDSClimbable`), `swim` (`MDSWater` with `swimmable` on), `glide` (jump held while falling), `fly` (the fly button, G or gamepad B: flies in any direction for `fly_time` seconds, filled again on landing), `grapple` (`MDSGrapplePoint`), `wall_run` (jumping beside a wall while pressing toward it runs up it, slowing to a stop, and over its top; jumping into an `MDSRunWall` while pressing left or right runs along the back wall over a pit; jump kicks off), `swing` (catches an `MDSSwingPoint` bar or rope in the air and swings on it like a pendulum, left and right pumping; jump lets go with the swing's speed), `shadow` (the shadow button, R or LT: leaves the player's shadow, and the next press takes the player back to it, `MDSPlayerPowers`), `slow_time` (the time button, T or the left stick press: everything but the player slows down for a few seconds), `rewind` (the rewind button, Y or the right stick press: puts the nearest `MDSRewindable` back as it was), `layer_shift` (the shift button, H or a first paddle: steps into the room's other plane, `MDSPlane`), `throw` (the throw button, B or RT: a blade that flies out and comes back, hitting on the way out and back, `MDSReturningWeapon`), `ground_pound` (down + dash in the air; breaks `cracked_floor`), `super_attack` (attacks break `reinforced` walls), plus `charge_attack` and `parry` for the attack controller.

To start the player with an ability, tick it **Already has** in the Dungeon or World dialog when making the area the game starts in, or set it in code with `world.set_start_abilities(["wall_jump"])`. The dialogs' start box (**Start the game here**, **Start the game in the first area**) is ticked for a world with no start room yet. When the world already starts in another room, the box names that room and is left unticked: ticked, the game starts in the new area instead (`move_start` on `MDSDungeonGenerator` and `MDSWorldGenerator`), and only then is Already has written. Unticked, the dialog says so under the plan. The game gives the world's start abilities on every new game and with every save loaded; a room scene played on its own has them too (with `MDSPlayer.abilities_without_game`).

Room objects:

- **`MDSAbilityPickup`** (`ability`: an `MDSAbilityData`): grants it, shows `MDSAbilityPopup`, and stays gone (`store_object()`).
- **`MDSPickup`** (`item`: an `MDSItemData`, `amount`), and `MDSHealthUpgrade` (fragments), `MDSManaUpgrade`, `MDSSlotUpgrade`, `MDSCurrencyPickup`.
- **`MDSBreakable`** (`kind`: `wall`, `cracked_floor`, `reinforced` or your own; `hits`; `requires`) and **`MDSSwitch`** (sets a flag; ONE_SHOT, TOGGLE, TIMED or CYCLE, which counts it through several values, or SET, which gives it one; on a hit, an interact or a step; `requires`).
- **`MDSHazard`** (spikes, thorns, a pit, a saw, a laser, a fire jet, a crusher or an electric fence; DAMAGE or RESPAWN; on always, on a timer, by a story flag or from game code, travelling, with built-in sounds; with `hurts_enemies` enemies can be lured into it) and **`MDSCheckpoint`** (where RESPAWN hazards send the player in that room).
- **`MDSPuzzle`**: a puzzle and its autosave. Once every condition of `solved_when` is met it is solved for good and the game saves; dying or loading brings the player back to it with it done. `reset_flags` start an unsolved one afresh as its room is entered.
- **`MDSRisingGround`**: sand, mud or a floor that rises and sinks between its `heights` with a story flag, lifting whoever stands on it. An `MDSSwitch` in Mode CYCLE (`steps`) turns it, and `flag:<name>=2` is met at that level. With a `thickness` it is a raft on the water, and with `counts` it stands one level higher for each condition that is met (each leak that is stopped).
- **`MDSSequence`**: its `MDSSwitch` children are to be used in the right `order` (a tune on pipes, tiles, levers); it sets a flag. **`MDSSequenceHint`** plays the order, or a part of it, to the player.
- **`MDSCurrent`**: moving water or air that carries the player (`flow`, `strength`), up a waterfall for one; they come to rest at its top and sink through it holding down. `runs_when` starts and stops it, so a valve can send one stream to one of several places.
- **`MDSPlane`**: what is in only one plane of a room. With the `layer_shift` ability the player steps between them (the `shift` action: H, a gamepad's first paddle) where nothing solid is in the way; what is in another plane waits. The plane is the flag `plane`. An enemy with `follows_planes` comes after the player.
- **`MDSPour`**: a switch that pours from one vessel into another, as much as fits (a jar of five, a jar of three, and exactly four are wanted); how much is in each is a flag.
- **`MDSRewindable`**, under an object: the player puts it back as it was with the `rewind` ability (Y, gamepad right stick press), for good or for `hold_time` seconds, or plays a moving body's last seconds backward.
- **`MDSAnchorable`**, under an object: the player holds it still in time for a few seconds with the `time_anchor` ability (the `anchor` action: N, a gamepad's second paddle), one thing at a time. Held, it hurts nobody and is solid, so what was in the way is a step. Every enemy can be held without one (`MDSEnemy.can_be_held`; bosses can't); `flag` is set while it holds.
- **`MDSPendulum`**: swings what is under it about itself (`angle`, `period`, `phase`): a great bell, a blade, a platform to ride on, which stays level. `swings_when` stops and starts it. With `swing` DEPTH it swings out toward the camera and back in through the play plane (for MDS 2.5D): it hits only as it goes by, and carries who boards it out and up. With `when_struck` it hangs still until it is struck.
- **`MDSToppling`**: a cracked column that comes down across the way when it is struck, hits who is under it, and lies there as a wall and a step until it is rewound.
- **`MDSSeesaw`**: a slab on a pivot that tips under who stands on it; a blow or a hard landing on its high end throws what is on the other.
- **`MDSWheel`**: a wheel whose platforms stay level and carry the player up and over; `turns_when` its stream runs.
- **`MDSTippingBasin`** with an **`MDSWave`** under it: it fills and tips, or a blow tips it; the wave knocks enemies over and carries the player.
- **`MDSSwingGate`**: a gate between two planes that a blow swings from one into the other, shoving enemies aside.
- **`MDSTurntable`**: an arm that turns flat, out of the play plane and in again on the other side, with who stands on it.
- **`MDSGeyser`**: struck, a column of water shoots up, lifts the player and throws enemies.
- **`MDSSpringboard`**: a bough or board that bends under who comes onto it, and throws them up.
- **`MDSBellJar`**: a glass bell on a cord; cut, it is a cage over an enemy and cover from shots over the player.
- **`MDSRoller`**: a stone roller; a blow sends it over enemies, and then it stands as cover.
- **Floats**: an `MDSRisingGround` with a `thickness` and `drops` falls on what is under it when its level goes down.
- **`MDSAppears`**, under any object: it is only there while its conditions (`when`) are met. A reward that lies there once the fight is won, a traveller who has moved on.
- **`MDSGong`**: struck by an attack it sends out a ring that stuns every enemy it reaches; then it has to come to rest (`time`).
- **`MDSTimeLoop`**: someone or something stuck in the same few seconds, freed by rewinding at the right moment, in one or more stages, with or without having to be hit while it hangs open. Story flags tell clips, hazards and barriers where it is.
- **`MDSSecretCover`**: the foreground over a hidden place fades as the player walks in and stays open in the save. It takes the Foreground layer's tiles and the foreground shapes inside its `size` when the game runs, has no collision, counts as a secret toward completion and plays `secret_found`. With the Room view's **Select** tool, select the foreground over a hidden room and press **Make secret cover**.
- **`MDSShortcutDoor`**: a shortcut in one node, a barrier with a switch on one side (`switch_side`). The switch sets the door's own `flag` (named for it when left empty), so it opens only from that side and stays open in the save; the analysis treats the way as one-way until then.
- **Platforms** (`MDSPlatform`: `size`, `one_way`): `MDSMovingPlatform` follows its `points` or a `Path2D` (`mode` PING_PONG or LOOP, `speed`, `wait`, `start` ALWAYS, ON_TOUCH or ON_CONDITION with a `condition` such as `flag:lever_1`); `MDSCrumblingPlatform` shakes when stood on, breaks and comes back (`shake_time`, `respawn_time`); `MDSTimedPlatform` appears and vanishes on a cycle (`on_time`, `off_time`, `phase`, blinking `warn_time` before it goes) or follows a `condition`; `MDSFallingPlatform` drops `delay` seconds after the player lands on it. The player rides them. The Room view's Effect tool drags a moving platform's route points.
- **`MDSElevator`** travels between named `stops` in one room: interact on it rides to the next stop, a call switch at each stop brings it (`call_switches`), and `go_to_stop("top")` sends it from code. **`MDSSpring`** launches the player `height` px up, the arc its `MDSMovementConfig` gives (`launch_velocity`). **`MDSConveyor`** carries what stands on it at `speed` px/s while `running`.

They set the `mds_grants` / `mds_requires` metadata the scanner reads, so the Progress and Issues tabs see them. All of them are in the Room view's **Effects** tool under **Gameplay Objects**, with an entry per enemy template, the boss arena and an NPC.

#### Adding an ability

1. Make an `MDSAbilityData` resource: `id = "wall_run"`, a display name, a description, an icon, and the `input_action` the popup shows.
2. Write its state, extending `MDSPlayerState`:

   ```gdscript
   class_name WallRunState
   extends MDSPlayerState

   func _init() -> void:
   	required_ability = "wall_run"   # only enterable while the game has it
   	trigger = Trigger.AIR           # tried by the player's air moves (GROUND, AIR or ANY)
   	priority = 50                   # higher is tried first

   func can_enter() -> bool:
   	return super() and player.wall_side() != 0 and player.held(&"dash")

   func physics_update(_delta: float) -> void:
   	player.velocity = Vector2(0, -player.config.climb_speed)
   	player.move()
   	if not player.held(&"dash") or player.wall_side() == 0:
   		go(&"Fall")
   ```

3. Add a node with that script under the player's `StateMachine` (in your copy of `mds_player.tscn`), named after the state.
4. Grant it with an `MDSAbilityPickup`, and gate rooms with `wall_run` in `requires`. List the resource in `MDSGameplay.abilities_database` so popups and "Requires …" notices use its name.

### Conditions

Gate `requires`, `MDSGateBarrier.requires`, area `objective_done_when`, dialogue lines' `condition` and shop entries' `condition` all take the same strings:

| String | Met when |
| --- | --- |
| `dash`, `ability:dash` | the ability is granted (or lent by equipment worn) |
| `item:red_key` | at least one `red_key` is carried |
| `item:health_fragment>=4` | at least 4 are carried |
| `flag:bridge_lowered` | the flag is set (an `MDSSwitch`, a dialogue line, your code) |
| `flag:flow=2`, `flag:flow>=2` | the flag has that value, or at least that. One that was never set has none (`at_start` on a switch in Mode SET sets it) |
| `!flag:bridge_lowered` | the rest is not met; works with every kind |
| `boss:Warden` | the boss was defeated |
| `object:Crypt_01/Chest` | the object was stored |

A barrier with `consume_items` uses up the items it requires. A map gate whose requirement isn't met yet (with `enforce_requirements`) shows "Requires Dash" in the toast. The Progress tab treats `item:` and `flag:` grants like abilities, and `item:x>=n` needs `n` pickups.

### Combat and hazards

- **Components:** `MDSHitbox` (an attack; team PLAYER, ENEMY or HAZARD), `MDSHurtbox` (where hits land; a team never hurts itself), `MDSHealth` (0.8 s of invulnerability, a hit flash) and `MDSKnockback`. Damage is `max(1, round(amount × resistance × multiplier) − defense)`.
- **Attacks (`MDSAttackController`):** a 3-hit ground combo and a 2-hit air combo by frame data, up and down attacks, a pogo bounce off enemies, breakables and hazards, a charged attack (`charge_attack`), a spell on `special` (an `MDSProjectile`, costing mana) and a parry (`parry`).
- **Feel:** hit-stop, `MDSRoomCamera.shake()` (skipped with the *Cut, never glide* camera motion), a white hit flash, gamepad rumble, and floating damage numbers (`MDSDamageNumber`, off by default). Each is a setting under `metroidvania_developer_system/gameplay/feel/`.
- **Hazards:** `MDSHazard` RESPAWN spikes and MDS's `MDSLava` hurt the player and put it back on its last safe ground (or the room's `MDSCheckpoint`); DAMAGE hazards and other environment effects hurt and knock back.
- **Status effects:** an `MDSStatusEffect` lasts a while: poison and burn hurt a little every tick (with no invulnerability and no hurt reaction), slow cuts speed and freeze holds still. An attack's `status` (with `status_chance`) and a hazard's `status` put one on what they hurt, and code calls `MDSHealth.apply_status()`. The target's resistance to its `damage_type` scales it (0: immune, 2: twice the ticks; a resistance below 1 also shortens a freeze and weakens a slow). Applied again, its `stacking` starts its time over, adds time, adds a stack or does nothing. The target is tinted with particles while one lasts, the player's sound bank plays `status_<id>`, and the HUD shows the player's with their time left. Statuses end at a bench, on death and with an item's `MDSCureEffect` (an antidote). The built-ins `poison`, `burn`, `freeze` and `slow` are in `gameplay/data/status/`.

#### Attack effects

**`MDSAttackFX`** plays an attack's effect once: a blade's arc as the player swings, a flash and sparks where a blow lands, fire, ice or lightning for a hit of that type, a body flickering or freezing as it is hit. There are thirty, each a `canvas_item` shader in `gameplay/shaders/attacks/`. All of them share `attack_fx.gdshaderinc`, so they all play by a `progress` value from 0 to 1 and take a `core_color` and a `glow_color`. Each is drawn on a quad that faces the way the attack goes and frees itself when it's done.

![The thirty attack effects half way through](docs/attack_fx.png)

- **Colours:** each effect takes the colours of whoever attacks. The player's are warm white and sky blue, an enemy's pale rose and red. The elemental ones keep their own colours: fire is orange whoever throws it. You can set colours at every level, and each overrides the one before:
  1. **A team's**, in the Project Settings: `metroidvania_developer_system/gameplay/fx/player_color` and `player_glow`, and `enemy_color` and `enemy_glow`.
  2. **One effect's**, from code: `MDSAttackFX.effect_colors["slash_arc"] = [core, glow]`. `effect_colors["player"]` or `["enemy"]` sets a team's the same way.
  3. **An attack's:** `MDSAttackData.fx_color` and `fx_glow`. Leave one transparent to keep the colour it would have had.
  4. **One play's:** the `colors` argument of `play()`, or `set_colors()` while it plays.

  **How strongly they glow:** the shaders' `intensity` (1 as they are, 0 gone, more brighter). Set it per attack with `MDSAttackData.fx_intensity`, or per play with `set_intensity()`.
- **Played by themselves** (the feel setting `feel/attack_fx`, on by default):
  - The player's swings (`MDSAttackController`) get an arc picked by how they go: forward an arc, up an uppercut, down a cleave, a charged one a burst, a ground pound a slam.
  - Every hit of a player or enemy hitbox or projectile gets an effect where it struck (`MDSHitbox`), picked by its damage type: `fire`, `ice`, `shock`, `void`, `poison`, `holy`, `wind`, `water`, `shadow` and `soul` each have one. A plain blow is a star (the player's), a critical flash (3 damage or more) or sparks (an enemy's).
  - Ice also freezes the body hit, shock electrocutes it, and an enemy's blow shakes the player's picture.
  - A parry flashes.
- **An attack's own:** `MDSAttackData.swing_fx` and `hit_fx` take an effect id, or `none` for no effect. Empty picks one as above.
- **From code:**
  ```gdscript
  MDSAttackFX.play("lightning_strike", room, enemy.global_position)
  MDSAttackFX.play("claw_rake", room, boss.global_position, -1.0, MDSAttackFX.Team.ENEMY)
  MDSAttackFX.play("freeze_overlay", player, player.global_position, 1.0, MDSAttackFX.Team.ENEMY, 1.0, player)
  ```
  The arguments, in order: the effect, the parent, where (global), the facing (1 right, -1 left), whose colours, the size, and a body to follow. "On the body" effects bend or tint what is under them through the screen texture, so they go over the body hit and follow it. `get_material_fx()` gives an effect's material, for its colours and `intensity`.

| Effect | Kind | What it is |
|---|---|---|
| `slash_arc` | Swing | A blade's arc swept from above down to the front |
| `crescent_wave` | Swing | A crescent of light thrown forward (a sword beam) |
| `thrust` | Swing | A stab: a straight streak shooting forward |
| `overhead_cleave` | Swing | A heavy cleave brought down from overhead |
| `spin_slash` | Swing | A whirlwind: the blade swept round twice |
| `claw_rake` | Swing | Three claw marks torn across one after another |
| `uppercut_arc` | Swing | A rising slash throwing sparks upward |
| `ground_slam` | Swing | A dome of force bursting up off the ground, dust flying |
| `charge_burst` | Swing | Motes gathering in, then a burst of light let loose |
| `dash_streak` | Swing | Speed lines streaming out behind a dash |
| `impact_star` | Impact | The flash where a blow lands: a four-pointed star |
| `spark_burst` | Impact | Sparks thrown out from the hit, arcing down |
| `shockwave_ring` | Impact | A ring racing outward, bending what is behind it |
| `ink_splash` | Impact | A splash of ink thrown from the wound |
| `crit_flash` | Impact | A critical hit: a blinding cross flare |
| `parry_flash` | Impact | A diamond of light snapping out from a parry |
| `shield_ripple` | Impact | A blocked hit: a shield's hexagons lit by a ripple |
| `fire_burst` | Impact | Fire licking up and out, embers flying (its own colors) |
| `ice_shatter` | Impact | Crystal shards flung out, frost glittering (its own colors) |
| `lightning_strike` | Impact | A jagged bolt cracking down onto the hit (its own colors) |
| `poison_cloud` | Impact | A sickly cloud welling up, bubbles rising (its own colors) |
| `void_rift` | Impact | A rift torn open, swirling into darkness (its own colors) |
| `holy_burst` | Impact | A radiant burst with rays fanning out (its own colors) |
| `wind_cut` | Impact | Thin blades of air whipping across (its own colors) |
| `water_splash` | Impact | A crown of spray and drops falling back (its own colors) |
| `shadow_bite` | Impact | Dark jaws snapping shut on the hit (its own colors) |
| `soul_drain` | Impact | Wisps spiralling in to the one who hit (its own colors) |
| `chromatic_hit` | On the body | The body's picture split red, green and blue and shaken |
| `freeze_overlay` | On the body | The body frozen: icy, frost at its edges, thawing (its own colors) |
| `electrocute` | On the body | Arcs crawling over the body, flickering (its own colors) |

#### Hurt particles

**`MDSHitParticles`** are particles that fly off whoever is hurt, player or enemy: blood or ink thrown the way the blow went, sparks off armour, embers from a burn, ice chips, feathers, little stars of light and so on. There are thirty. Each is a one-shot burst of `CPUParticles2D` with a small texture drawn in code, so it runs on every renderer, and it frees itself when the last particle is gone.

![The thirty hurt particles just after they burst; the last row in a palette of four colours, glowing strongly](docs/hit_particles.png)

- **One colour or several:**
  - **In one colour,** each particle goes from that colour to a second as it fades. That's the colours of whoever is hurt (the player's or an enemy's, from the same Project Settings as the attack effects), unless the kind has an element's own: ice chips are ice blue.
  - **In several (a palette),** each particle is one of the colours, picked at random, fading out at the end. Some kinds have a palette of their own: embers, holy motes, leaves, petals, crystal shards, rock debris and star bursts.
- **Glow:** 0 is none (drawn over what is behind), 1 glows (added to what is behind), and more is brighter still. The glowing kinds (sparks, embers, motes, orbs, stars) are 1 by default and the rest 0. The Project Settings' `fx/particle_glow` scales how strongly all of them glow.
- **Setting colours and glow:** the first one given wins.
  1. One burst's `colors`, `palette` and `glow` in `burst()`, or `set_colors()`, `set_palette()` and `set_glow()` before it bursts.
  2. The hurt one's hurtbox, for its own blood: `particle_color`, `particle_fade`, `particle_palette`, `particle_glow`.
  3. The attack's: `fx_color`, `fx_glow`, `particle_palette`, `particle_glow`.
  4. From code, by kind: `MDSHitParticles.palettes["sparks"] = [Color.GOLD, Color.WHITE]`, `MDSHitParticles.glows["ink_drops"] = 1.5`, and `MDSAttackFX.effect_colors`.
  5. The Project Settings' team colours.
- **Size:** how big each particle is, 1 as they are and 2 twice as big; they still fly as far. Set it on the hurtbox's `particle_size` (times the attack's `particle_size`), an enemy's `particle_size` (0 keeps its hurtbox's), one burst's last `burst()` argument or `set_particle_size()`, by kind from code (`MDSHitParticles.sizes["sparks"] = 2.0`), and for all of them with the Project Settings' `fx/particle_size`.
- **Dropdowns in the inspector:** `hurt_particles` (hurtbox, enemy) and `hit_particles` (attack) list the 30 kinds and `none`; `damage_type` (attack, enemy) lists the damage types the kit knows (`MDSDamageInfo.TYPES`). The empty entry at the top means automatic, and you can still type a name of your own, for resistances.
- **Played by themselves** (the feel setting `feel/hurt_particles`, on by default): every hit of a hitbox or projectile throws them off the one hurt. Which ones, in order:
  1. the attack's `MDSAttackData.hit_particles`;
  2. the hurtbox's `MDSHurtbox.hurt_particles` (a bird's feathers, a golem's rock);
  3. the damage type's (`fire` embers, `ice` chips, `shock` sparks, `poison` droplets, `void` motes, `holy` stars, `water` droplets, `wind` leaves, `shadow` wisps, `soul` orbs, `earth` rock);
  4. for a plain blow: sparks if it's heavy, otherwise drops (the player's) or ink (an enemy's).

  `none` turns them off at any level.
- **From code:**
  ```gdscript
  MDSHitParticles.burst("feathers", room, bird.global_position, Vector2.UP)
  MDSHitParticles.burst("star_burst", room, at, Vector2.UP, MDSAttackFX.Team.ENEMY, [], 1.0, PackedColorArray([Color.GOLD, Color.HOT_PINK, Color.CYAN]), 2.0)
  ```
  After the kind and where, `burst()` takes, in order:
  - the way they fly;
  - whose colours;
  - your own `[colour, fade-to colour]`;
  - the size;
  - a palette;
  - the glow.

| Particles | Shape | What they are |
|---|---|---|
| `blood_spray` | dot | Drops thrown the way the blow went, falling |
| `ink_drops` | dot | Blots of ink splattering out and dropping |
| `sparks` | spark | Sparks off armour or a blade, streaking |
| `metal_shards` | shard | Bits of metal knocked off, tumbling (their own colors) |
| `bone_chips` | square | Chips of bone flying and tumbling down (their own colors) |
| `dust_puff` | soft | A puff of dust swelling and settling (their own colors) |
| `smoke` | soft | Smoke curling up from the wound (their own colors) |
| `embers` | dot | Embers rising and drifting from a burn (their own colors) |
| `ash` | square | Flakes of ash drifting down (their own colors) |
| `ice_chips` | shard | Chips of ice breaking off (their own colors) |
| `snowflakes` | flake | Snowflakes spinning out and drifting (their own colors) |
| `frost_mist` | soft | A cold mist breathed out (their own colors) |
| `electric_sparks` | spark | Crackling sparks of electricity (their own colors) |
| `static_flicker` | dot | Specks of static flickering about (their own colors) |
| `poison_droplets` | dot | Poison spattering up and falling (their own colors) |
| `acid_bubbles` | ring | Bubbles of acid rising and popping (their own colors) |
| `void_motes` | dot | Motes of void pulled back into the wound, swirling (their own colors) |
| `shadow_wisps` | soft | Wisps of shadow curling away (their own colors) |
| `holy_motes` | star | Little stars of light rising (their own colors) |
| `feathers` | feather | Feathers knocked loose, drifting down (their own colors) |
| `leaves` | leaf | Leaves torn off a plant creature (their own colors) |
| `petals` | leaf | Petals scattering (their own colors) |
| `slime_blobs` | dot | Blobs of slime flung off |
| `water_droplets` | dot | Droplets of water splashing up (their own colors) |
| `crystal_shards` | shard | Glowing crystal shards breaking off a crystal creature |
| `soul_orbs` | soft | Orbs of soul light rising out (their own colors) |
| `rock_debris` | square | Bits of rock knocked off a stone creature (their own colors) |
| `sand_spray` | dot | A spray of sand (their own colors) |
| `star_burst` | star | Stars knocked out of the one hit, cartoon-style |
| `heart_shards` | shard | Shards of a lost heart (a mask of health) breaking off |

### Enemies and bosses

`MDSEnemy` is a `CharacterBody2D` in the `enemy` group with health, a hurtbox, a contact hitbox, knockback, an `MDSPlayerDetector` and its own state machine. Its `respawn` decides whether it comes back: on every room load, after a rest on a bench (the default), or never (`mark_defeated()`). A defeat rolls its `MDSEnemyData` drops and currency, and counts in the Bestiary.

Templates (`gameplay/enemies/templates/`, each a scene): **`MDSWalker`** (patrols, turns at walls and ledges, chases on sight), **`MDSFlyer`** (hovers and swoops), **`MDSTurret`** (aims and fires projectiles), **`MDSCharger`** (telegraphs, charges, is stunned by walls) and **`MDSAmbusher`** (hides, bursts out near the player). `MDSSpawner` sends waves for arenas.

**Finding a way round.** Flyers and walkers steer around walls to reach the player: when a room with enemies or spawners loads, `MDSWorldGame` gives it an `MDSRoomNavigation` built from the same solids the room check copies (tile layers, solid freeform shapes, static bodies), and `MDSEnemy.steer_toward` follows it. A flyer swoops and flies home along it; a walker chases along it and steps off a ledge when the player is below. Turn it off for one enemy with `use_navigation`, or for the whole game with `MDSWorldGame.room_navigation`. Add an `MDSRoomNavigation` to a room yourself to set how far paths keep from walls (`agent_radius`) or the space to cover (`bounds`).

#### Adding an enemy

Instance a template scene and change its exports, or extend `MDSEnemy` and give it states:

```gdscript
@tool
class_name Hopper
extends MDSEnemy

@export var hop := Vector2(120, -420)

func _make_states() -> Array[Node]:
	var wait := Wait.new()
	wait.name = "Wait"
	var jump := Hop.new()
	jump.name = "Hop"
	return [wait, jump]          # Hurt and Dead are added for you

class Wait extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.halt(delta)
		enemy.move()
		if elapsed() > 1.0 and enemy.sees_player():
			go(&"Hop")

class Hop extends MDSEnemyState:
	func enter(_previous: StringName, _data: Dictionary) -> void:
		enemy.face_player()
		var h := (enemy as Hopper).hop
		enemy.velocity = Vector2(h.x * enemy.facing, h.y)

	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.move()
		if enemy.is_on_floor() and elapsed() > 0.1:
			go(&"Wait")
```

Give it an `MDSEnemyData` (stats, drops, currency) and place it in a room scene.

**Fights in waves:** an **`MDSWaveArena`** shuts its `doors` as the player walks in and brings its enemies wave by wave: each child node (`Wave1`, `Wave2`...) holds the enemies of one, placed where they are to stand. The last one fallen, the doors open for good and `flag` is set; an `MDSPuzzle` solved when that flag is set saves the game. If the player dies, it starts over.

**Bosses:** `MDSBoss` (an `MDSEnemy` in the `boss` group; `boss_name` is also its `mds_boss_name` metadata) fights in phases (`MDSBossPhase`: a health threshold, its attack states and speed). An **`MDSBossArena`** starts the fight when the player walks in: its `MDSArenaDoor`s shut, `MDSMusic.play_boss()` plays, the camera director frames the fight, and the HUD shows the boss bar. When the boss falls it is recorded (`is_boss_defeated()`, `boss:<name>`), the music ends, the doors open and the arena can grant an ability. If the player dies, the fight starts over on the next visit. Doors that stay shut until the boss is beaten are ordinary `MDSGateBarrier`s with `requires = ["boss:<name>"]`.

#### Fights made of moves

`MDSMoveBoss` and `MDSMoveEnemy` fight with **moves** (`gameplay/moves/`): resources you put together in the inspector or in code, instead of writing a state for each attack. There are three ways to get a fight:

1. **Use a recipe.** Set a boss's `recipe` to a ready-made fight from `MDSMoveRecipes`, and change it from there.
2. **Build it in the inspector.** Give the boss `phases` of `MDSMovePhase`. A phase has `moves`, an `opening` and `reactions`. Moves are `.tres` resources, so you can share them between enemies.
3. **Inherit it in code.** Extend `MDSMoveBoss` and override `_make_phases()`:

```gdscript
class_name Hopper
extends MDSMoveBoss

func _make_phases() -> Array[MDSBossPhase]:
	var hop := MDSMoveLeap.of(MDSMove.Anchor.PLAYER, 300.0)
	var shots := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, 5)
	shots.when = [MDSMoveCondition.make(MDSMoveCondition.Kind.HEALTH_BELOW, 0.5)]
	var attacks := MDSMovePick.of([hop, shots] as Array[MDSMove])
	return [MDSMovePhase.of(1.0, MDSMoveSequence.of([attacks, MDSMoveWait.of(0.5)]))]
```

An ordinary enemy works the same way: extend `MDSMoveEnemy` and override `_make_moves()`, or set its `moves`.

**Actions:**

| Move | What it does | For example |
|---|---|---|
| `MDSMoveWait` | Stands still, facing the player | The rest between attacks |
| `MDSMoveDash` | Rushes in a line, with a warning, `bounces` off walls and a `skid` along the floor | A lunge, a swoop, a retreat, a whirlwind |
| `MDSMoveLeap` | Jumps in an arc to a place, ending at the top or on landing, where it can slam | A leap at the player, a jump into an aerial attack |
| `MDSMoveFly` | Flies to a place, or hovers over one | Rising to the ceiling, following over the player |
| `MDSMoveVanish` | Leaves the fight and comes back elsewhere, with a marker first. It can't be hit while gone | Travel under the floor, a teleport |
| `MDSMoveStrike` | One swing: windup, hit, recovery | Chain them for a double or triple cut |
| `MDSMoveZones` | Places that warn, then hurt, or stay as walls to cut down (`MDSCombatZone`) | Fireworks, columns, thorn walls |
| `MDSMoveShoot` | Fires from itself, the ceiling or a ring, at the player or where the player was. Shots can bounce, go off on a fuse and be knocked away (`MDSBossShot`) | Falling rocks, a fan, bombs |
| `MDSMoveSummon` | Calls enemies, or a `partner` that must fall too | Adds, a second boss |
| `MDSMoveGuard` | Blocks hits for a moment, and answers one with its `riposte` | A parry |
| `MDSMoveCue` | A beat with no hit: camera shake, a flag, a signal, dialogue, a sound | A roar, marking a once-only attack as done |

**Patterns:** `MDSMoveSequence` (one after another), `MDSMovePick` (one of them: at random by `weight`, the first that can start, or in turn), `MDSMoveRepeat` and `MDSMoveParallel`.

**On every move:** `when` (conditions to start), `cancel_when` (conditions to stop), `weight`, `cooldown`, `animation`, `interruptible`, `damage` and `attack`. An `MDSMoveCondition` tests where the player is, the enemy's health and phase, a recent hit, a flag, its summons, the floor, a wall, or chance, and can be inverted.

**On a boss:** `stagger_hits` and `stagger_time` make it reel after a number of hits, on any `MDSBoss`. They are off by default, so existing bosses don't change. A stagger or a phase change stops the current move and clears what it left in the room, except partners. A `partner` keeps the arena's fight going until it falls too. Only the last to fall records the boss as defeated, so dying partway through brings all of it back.

**Recipes:**

| Recipe | The fight |
|---|---|
| `swooper` | A flyer that dives and skids, then rams the ceiling to bring down rocks and adds |
| `twin_swooper` | The same, and it calls a second one at half health, or when it dies first |
| `showman` | A bouncing whirlwind, fireworks, bombs, flutters and travel under the floor. At half health, columns of fire |
| `duelist` | A fencer: lunges, cuts, a leaping spin, a parry and riposte, a slash at the player's spot. Three phases, and reactions to a player too close |
| `possessed_duelist` | Dives through the floor between long lashes, arcing shots and columns. Four phases |
| `hanging_matriarch` | Hangs from the ceiling: three swipes from above, thorn walls to cut down, flying adds, and at low health a full row of walls. It drops when staggered |

The recipes are starting points with placeholder looks and untuned numbers. They have been run by headless tests, not judged by playing them. To see how they map onto known fights and what isn't covered (such as grabbing the player), read [docs/combat_moves_plan.md](docs/combat_moves_plan.md).

**Move library and combat styles:** 151 ready-made moves (`MDSMoveLibrary`), in fifteen kinds (melee, leaps and slams, charges, flying, projectiles, thrown and beams, zones, summons, tricks, combos, and the specials of a fighting game: ranged specials such as acid spit and fireballs, rushes and kicks such as the zig-zag slam, wind and storm such as the wind swirl, earth, ice and fire, and combo strings), plus `random_one`, which does one of the moves it holds at random each time. Twenty **combat styles** (`MDSCombatStyles`) are built from them, such as `blade_dancer`, `burrowing_wyrm`, `storm_herald` and `void_sovereign`. Set `style` on an `MDSMoveEnemy` for a light version, or on an `MDSMoveBoss` for two to four phases that escalate. Eight new moves came with them: beams, floor shockwaves, returning blades, circling orbs, wind, trails, burrowing and homing shots. Each style also has its own shader effects (`MDSFightFX`, in `fight_fx`): every move it does plays them, from its swings, slams and shots to its zones, vanishes and roars, in its colors. Each move can have a **look** (`MDSMoveLook`, in `look`): what its zones, beams and waves are made of (laser, fire, ice, lava, acid, lightning, void, water, earth spikes or wind) and what its shots are (orbs, fireballs, acid bubbles, ice shards, rocks, sparks, void orbs or blades), each drawn by a shader, with its own effects. Any look goes on any move. A move without one wears the look of the move holding it, and library moves come in the look of their element. Every move and style is listed in [docs/combat_styles.md](docs/combat_styles.md), with the looks.

#### The Fight editor

Choose **Fight editor** in the first drop-down of the MDS panel to see a fight as a graph. It covers `MDSMoveBoss` and `MDSMoveEnemy`, and it edits the same resources you would edit in the inspector, so there is nothing extra to save or ship.

- **Open a fight:** select a boss or enemy in the scene, pick one from the list of fighters in the open scene, or open a `.tres` file of a phase or move.
- **Start one:** choose a recipe to start from, or a combat style (for bosses and enemies). A recipe, a style, or a boss's fight from a `@tool` script, shows read-only until you press the button in the banner above the graph, which makes it yours to edit. A script without `@tool` can't run in the editor, so its fight isn't shown.
- **Change it:** select a node to edit its fields and conditions in the side panel. The fields come from the move's exports, so a move class of your own gets them too. Each phase of a boss has a tab.
- **Looks:** a selected move's **Look** section picks a preset (fire, ice, lava, acid...), copies its look and pastes a copy on another move, and can give its look to every move it holds. The look's areas, shots and effects are menus below it. A move without a look says whose it wears.
- **Ready-made moves:** the **Move library** section lists the library's moves by kind, with a filter. **Add** puts the selected moves where "Add a move" says, and **Add as random** puts in one `random_one` holding them all.
- **Rearrange it:** add moves from the side panel, drag a line to put a move under another parent, pull a line off to remove it, and drag a node up or down to change its order. Nodes lay themselves out, and their positions aren't saved.
- **Remove a move:** **Remove only it** takes out just that move, and the moves it holds take its place under its parent, in their order. **Remove all** takes it out with everything in it. Deleting a node, or pulling its line off, asks which you want when the move holds others. Only one move fits in a single place, such as a phase's moves, so a move holding several can only go with them there.
- **Switch moves off to test:** each node has an on/off box, and **On / off** and **All on** are in the side panel. A move that is off (`MDSMove.enabled`) is skipped in the fight, with everything in it: a pick never picks it, a sequence goes on to the next move, and run on its own it ends at once. Off moves and what they hold are dimmed in the graph, and the checks list them. Through MCP, `mds_fight_edit`'s `set` takes `{enabled: false}`, and `all_on` switches every move back on.
- **Undo:** edits go in the editor's undo history. A move saved as its own `.tres` file is written as soon as you change it, and it can be shared, so the panel says where else it is used and can make a separate copy.
- **Check it:** problems such as an empty pick, or two phases that start at the same health, are listed under the graph.
- **Watch it run:** while the game runs from the editor, the moves a fighter is doing light up, with its phase, health, cooldowns and flags. Running games report this only when the debugger is attached.

Nobody has judged how it feels yet. Besides the headless tests, the GPU tests play the boss moves demo's Showman fight in a real window and compare two moments of it with golden pictures (see below). See [docs/combat_moves_plan.md](docs/combat_moves_plan.md) for what differs from the plan.

#### Character animations

The player, any enemy and any boss take your own art through one resource, `animations` (`MDSCharacterAnimations`). Without it, or while it has no frames, they keep their built-in drawing.

- **Set it up:** select the character and press **Set up animations...** above `animations` in the inspector, or **Animations...** in the Fight editor. Add spritesheets from the project, or copy them in with **From computer...**. Cut them by frame size or by columns and rows. Then pick a state or move and drag over its frames. Several sheets, or one for everything, both work.
- **Fill quickly:** **Fill from rows** gives the selected states and moves a sheet's rows in order. **Match names** uses a sheet called `player_run.png` for `run`.
- **Frame by frame:** the **Frames** strip under the sheet shows the selected animation's frames in order. Tick **Add to the end** and drag over cells, of this sheet or another, to add them; **+ Pictures...** adds pictures as frames of their own. Select a frame to move it (◀ ▶), **Duplicate** or **Delete** it (or press Delete), set its **Length** (2 shows it twice as long; **All** gives every frame that length) and its **Offset** (moves that frame alone). **Reverse** turns the frames round, and **Plays** makes the animation play forward, in reverse or ping-pong. The preview's **Pause**, **|◀** and **▶|** step through it a frame at a time. Dragging over a sheet without Add to the end replaces that sheet's frames and keeps the others.
- **From Aseprite:** **Aseprite...** takes a sprite sheet exported from Aseprite (File > Export Sprite Sheet, with JSON Data, Hash or Array, and Tags ticked) or an `.aseprite` file. Each tag becomes the animation its name says (`Attack` for `attack`, `Run` for `run`, any other name an animation of that name), with Aseprite's frame lengths, its direction (forward, reverse, ping-pong) and its repeat (a tag that repeats plays once). Without tags all the frames go to the selected row. Files from outside the project are copied into a folder you pick. An `.aseprite` file is exported by Aseprite itself: set where it is in Editor Settings (`metroidvania_developer_system/aseprite/path`) or the `ASEPRITE` environment variable, if it isn't found where it is usually installed. **Reimport** reads the exports again after you change the art.
- **Pictures of single frames:** **Picture frames...** takes pictures such as `run_01.png, run_02.png, jump_1.png`: those named alike make one animation, in number order, for the state or move their name says.
- **What gets an animation:** every state by its name (`idle`, `air_dash`, `stagger`), every kind of move (`strike`, `dash`, `shoot`...), and each player attack (`attack_slash_1`, or `attack` for all). One move of a fight can have its own: give its `animation` a name.
- **Missing ones** show the nearest there is (an air dash shows the dash, then run, then idle). `fallbacks` on the resource changes that for one character.
- **Timing:** hits come from the move's or attack's own timers. **Fit** stretches an animation to the length of its move, attack or death, and speeds up with the phase. Otherwise it plays at its own fps.
- **Sharing:** **Save as...** makes a `.tres` that several characters can use. The project setting `metroidvania_developer_system/gameplay/look/player_animations` gives every player one. **Clear** goes back to the built-in look.

A `Visual` node of your own, an `AnimationPlayer` or a `SpriteFrames` (the resource's `frames`) still work. In the editor, enemies show their idle frame; the player shows its art when the game runs.

### Items, equipment, economy and NPCs

- **Items:** `MDSItemData` (KEY, CONSUMABLE, EQUIPMENT, UPGRADE or COLLECTIBLE, with an optional `MDSItemEffect` such as `MDSHealEffect`), counted by `MDSGameplay` (`add_item()`, `remove_item()`, `use_item()`).
- **Equipment:** `MDSEquipmentData` charms cost slots (3 to start; `MDSSlotUpgrade` adds one), add their `stat_mods` to the player's stats and movement, and lend their `grants` abilities only while worn. By default they can only be changed while resting on a bench (`equip_at_bench_only`).
- **Shops:** `MDSShop` (an NPC with an `MDSShopInventory`: a price, stock and condition per entry; stock is saved) opens `MDSShopScreen`.
- **NPCs and lore:** `MDSNPC` talks through `MDSDialogueBox` (`MDSDialogueData` lines with a speaker, a portrait, a condition, a flag to set and choices; `alt_dialogues` pick another conversation by condition). `MDSLoreTablet` adds a Journal entry.
- **Cutscenes:** an `MDSCutscene` is a list of steps (`MDSCutsceneStep`): lock and unlock the player, hold the camera on a node or frame an area, walk the player or move an actor to a marker, a dialogue, a wait, a flag, a branch on a condition, an animation, a sound, a music change, a fade and a full-screen video (`VIDEO`, an `.ogv` file). A step with `wait` off runs beside the next ones. An `MDSCutsceneTrigger` (Effects tool > **Gameplay Objects** > **Cutscene trigger**) plays it once as the player walks in or presses **interact**; an `MDSCutscenePlayer` plays it as the room starts (`autoplay`) or from code (`await play()`). The player can skip a `skippable` cutscene with Start or Esc: the steps left are done at once, so flags, positions, the fade and the music end up as if it had played. The inspector of either node has **Preview cutscene**, which plays the room from there and runs the cutscene at once, and lists its problems (a missing dialogue, a branch to no label, a path not in the room). `mds_cutscene_create` builds one from MCP.
- **Quests:** an `MDSQuestData` has a title, a description, steps (`MDSQuestStep`) done one after another and rewards (items, money, flags). It starts from code (`start_quest()`), from a dialogue line's `start_quest`, or by itself once its `start_when` is met. Each step is done when its `done_when` condition is met (`item:herb>=2`, `boss:Warden`, `flag:x`, an ability) or when code calls `complete_quest_step()`. While a step is the one to do, the map shows a quest marker in its `marker_room` and the objective banner shows its text. The pause menu's Journal lists the quests started (and those not `hidden`) with their steps so far. Doors and objectives can wait for a quest with `quest:<id>`. The Progress tab lists each quest's steps with the sphere it can first be done in, and the Issues tab names a step that can never complete. Quests are saved with the game.
- **Talking to anything:** an `MDSDialogueTrigger` (Effects tool > **Gameplay Objects** > **Dialogue trigger**) on a door, a chest, a statue or a sleeping boss starts its conversation. It starts when the player presses **interact** in it, or as the player walks in (`trigger` TOUCH). It speaks with `speaker_name`, else its parent's name. `once` (kept in the save), `condition` and `alt_dialogues` work as on NPCs. A boss says `intro_dialogue` as its fight starts and `defeat_dialogue` as it falls. Shops say their greeting before the shop opens.
- **How the text comes in:** letter by letter (`MDSTextRevealLetters`: `letters_per_second`, with a beat after commas and a longer one after full stops) or word by word (`MDSTextRevealWords`). Set the style on a line (`MDSDialogueLine.reveal`), on a conversation (`MDSDialogueData.reveal`) or on the box (`MDSDialogueBox.reveal`). The line's style wins, then the conversation's; with none set, the box types letters at `chars_per_second`. For a style of your own, extend `MDSTextReveal` and return how many characters show after a time:

  ```gdscript
  class_name TextRevealHalves extends MDSTextReveal
  func visible_characters(text: String, elapsed: float) -> int:
      return text.length() if elapsed >= 1.0 else text.length() / 2
  ```

  The player's **Text speed** option (Slow, Normal, Fast, Instant) scales every style (`use_text_speed_option` off ignores it), and `characters_shown` tells a typing sound when to play. Lines with `from_player` are the player's: named `player_name`, with `player_portrait` on the right. The other side is named by whoever started the conversation (`get_dialogue_name()`: an NPC's or shop's `npc_name`, a boss's `boss_name`, a trigger's).
- **Spoken lines:** give a line a recording (`MDSDialogueLine.voice`) and it is spoken as the line comes up, in place of the typing sound; going on to the next line stops it. An `MDSLoreTablet` has a `voice` too. Voices play on the audio bus named in `MDSDialogueBox.voice_bus`, **Voice**: add a bus of that name to your bus layout (the Audio panel at the bottom of the editor) and players get a volume for it in the options. Without one they play on SFX.

### Death, saving and settings

When the player dies it goes back to its last bench (`return_to_save_point()`), its health and mana fill, and the setting `death_penalty` decides the cost: NONE, LOSE_PERCENT, or CORPSE (the default: the currency is left in an `MDSCorpse` where the player died; touching it gets it back, dying again first loses it). `death_reverts_to_save` loads the save instead. `progression` is UPGRADES (the default) or LEVELS (XP from enemies, `MDSLevelCurve`).

The kit's progress is saved in MDS's save file under `ext.gameplay`: items, currency, equipment, flags, health, mana, the enemies defeated since a rest, shop stock, the corpse, play time and deaths. A save made before the kit loads with the kit's defaults, and the data carries a version (`MDSGameplay.MIGRATIONS`). `MDSTitleScreen` offers three save slots.

**Options** (`MDSOptionsMenu`, saved in `user://mds_options.cfg`): volume per bus, rebinding for keyboard and gamepad, fullscreen and VSync, game speed 50–100%, assist mode (damage taken ×1, ×0.5 or ×0), screen shake and flash intensity, camera motion (*Cut, never glide*), text size 100/125/150%, text speed (Slow, Normal, Fast, Instant), keyboard or gamepad glyphs, and a glide toggled by a press instead of held, and the language once the game has a translation (*Auto* follows the system's). The screens are navigated with the focus (a keyboard or a gamepad), and they share `gameplay/ui/mds_gameplay_theme.tres`.

### A health bar

The HUD shows the player's health as marks. Set `health_look` on the `MDSHud` to **Bar** for one flowing bar instead, with the mana and the boss's health drawn the same way:

- **A hit** takes its piece off at once; the piece stays a moment in another color, then drains away, so the player sees what it cost.
- **Healing** shows how far it will go, and the bar flows up to there.
- **With little left** (`low_health`) it changes color and beats.
- **An upgrade** makes the bar longer (`bar_px` for each point, up to `bar_max_length`). Small marks along its edge (`bar_marks`) show the points.
- **A boss's bar** is marked where its phases begin.

With five health a bar would move in fifths only. `health_unit` on `MDSGameplay` says how much health a point is worth: at 20 the player has 100, and a hit of one point takes 20. Everything is still given in points (damage, healing, upgrades, charms, levels), so fights take as many hits as before, and assist mode's half damage really is half. Saves made with another unit are brought over as they load.

`MDSHealthBar` also stands on its own: give it a size and call `show_value(current, maximum)`.

### Menu themes: the whole game's look

Everything the kit shows a player can wear one of ten themes, made for types of games, or one of your own. You pick it, and it is the only one players see: the game has no setting for it. A game without a theme looks as it always did.

![Ten menu themes: the map and the inventory of each](docs/menu_themes.png)

![The same ten over a game: the health and mana bars, a notice, a prompt, a boss's bar and dialogue](docs/menu_themes_in_game.png)

**Scenes > Menu themes (menus, health bar, dialogue)...** in the World panel shows them all, drawn live, with a preview of your own world's map, of an inventory and of what stands over the game (**In the game**). **Use in this game** puts the theme in the world's settings (`menu_theme`), **Use no theme** takes it out.

| For 2D games | Suits | For 2.5D games (with MDS 2.5D) | Suits |
|---|---|---|---|
| **Mapmaker's Journal** | Exploration and hand-drawn adventures | **Palace of Sand** | Acrobatic desert and palace adventures |
| **Ironglass Cathedral** | Gothic action games, castles and curses | **Paper Theatre** | Storybook and cosy games |
| **Canopy** | Nature and spirit platformers | **Brassworks** | Steampunk, clockwork and machine worlds |
| **Deepscan** | Science fiction and lonely space stations | **Crystal Deep** | Glowing caves and dreamlike worlds |
| **Cartridge** | Pixel art and retro games | **Neon District** | Cyberpunk cities and fast combat |

**Design your own:** the ten are templates. **Copy it to design my own** makes a file in `res://menu_themes/` (an `MDSMenuTheme`) that you change on the right, with the preview beside it: colors, type, the frames of the panel, tabs, buttons and items, what the screen and the panel are made of, how the map draws rooms (ten ways), the player's mark, and how the inventory lays its items out (list, grid, honeycomb, shelves, cards, carousel or ring). Each change is saved, and **Undo the last change** takes it back. It is a resource like any other, so the Inspector and the MCP tools change it too.

![The theme designer](docs/menu_theme_designer.png)

- **Outside the menu too:** the health, mana and boss bars, the dialogue box, the shop, the ability popup, notices, objectives, the names of areas, prompts in the world, the small map, the title with its save slots and options, and MDS 2.5D's credits. Turn **Whole Game** off (`MDSMenuTheme.whole_game`) for a theme that dresses only the pause menu.
- **Everything in the menu follows it:** the map and the inventory are drawn by the theme, and the other tabs (Equipment, Journal, Bestiary, Options, Quit) wear its colors, type and frames.
- **Items without an icon** get a picture the theme draws, picked from the item's category and name. Your own icons show as they are.
- **Text sizes** from the Options work in every theme, and every item can be reached with a keyboard or a gamepad.
- **One menu alone** can have its own: `MDSPauseMenu.menu_theme` in the Inspector goes before the world's.
- **Exporting:** the default *Export all resources* takes the theme along. With *selected scenes* or *selected resources*, add its file: the world file names it by its path, which the export doesn't follow. A theme that is missing leaves the menus as they are without one.
- **Fonts:** the themes' fonts are under the SIL Open Font License, each beside its license (`gameplay/menu/fonts/`, `addons/MDS25D/menu_themes/fonts/`), and may ship with your game. They hold Latin letters; others come from the player's system fonts, so for a game in another script give your theme a font that has it.

### The game in the player's language

Everything the kit shows the player (menus, notices, prompts, the HUD, the dialogue box) goes through Godot's translation in its main domain, the one your game's own translations are in (Project Settings > Localization), so one change of language turns all of it together. The kit ships its own text translated into Russian, Hindi and Tamil (beta, `locale/game/`), and adds those catalogs as the game starts (`MDSGameText`); a text with no translation shows as written.

- **The game's own words** are translation keys: an item's, equipment's or ability's name and description, an enemy's name and bestiary text, who speaks in a conversation, the lines and the choices, NPC names, lore tablets, prompts, and each area's title, subtitle and objective in the world file. Ids, flags and conditions are not translated, so saves and conditions work in every language.
- **Export > Game text to translate (.pot)** in the World panel (or the MCP tool `mds_export` with `pot`) writes `res://locale/game_text.pot`: the kit's texts and every one of your game's, each once, with the files it comes from. Translate it into a `.po` per language (Poedit, or any translation tool), add those to Project Settings > Localization, and the Options get a Language row.
- **In your own scripts** use `MDSGameText.tf("Found %s", [name])` for text put together with values, so the pattern is translated before the values go in; text set whole on a label or button is translated by Godot as it shows.
- **Right to left:** in Arabic, Urdu, Persian or Hebrew the dialogue box reads right to left, but only when the game has that translation, so a game in English stays left to right on an Arabic system.
- **Letters, not code points:** the typewriter shows a Hindi or Tamil letter with its joined marks at once, never half of one (`MDSGameText.letter_ends`).
- **Fonts:** letters the theme's font lacks come from the player's system fonts, which Godot falls back to by itself. For the same look on every machine, set a font that covers your languages (Noto fonts cover them all) in your theme.

### Sound effects

**`MDSSfx`** (a child of the game, named Sfx; Create game scene adds it) plays the game's sound effects from an **`MDSSoundBank`**, and hears the kit by itself, so there is nothing to wire up. Each moment asks for an event by name:

- **Player:** `player_jump`, `player_double_jump`, `player_land`, `player_footstep`, `player_dash`, `player_hurt`, `player_death`.
- **Combat:** `attack_swing`, `attack_hit`, `parry`, `enemy_hurt`, `enemy_death`.
- **World:** `pickup_item`, `pickup_currency`, `ability_gained`, `break_wall`, `secret_found` (a secret cover opens), `switch`, `door` (gates and arena doors), `bench_save`.
- **Menus and dialogue:** `ui_move`, `ui_confirm`, `ui_back`, `dialogue_blip`.
- **Everything else the kit does** has one too: the player's other moves, puzzles, rewinding, rising ground, currents, planes, elevators, bosses, statuses. `MDSSoundBank.DEFAULT_EVENTS` lists them with what each is for.
- **Of their own, when the bank has them:** `player_footstep_<surface>` and `player_land_<surface>` (the `surface` of an `MDSPlatform` or `MDSRisingGround`, else of the room or its area in the world), `ground_moves_<surface>`, `player_<state>` for any state of the player, and `dialogue_blip_<speaker>`: a voice for each who speaks (the player's is `dialogue_blip_player`).

An event (**`MDSSoundEvent`**) with no stream is silent, so a game can start with no sound files and add them one at a time. **Scenes > Sound bank** makes `res://sound_bank.tres` with every event, sets it in Project Settings (`metroidvania_developer_system/gameplay/audio/sound_bank`) and opens it in the Inspector. There you drop audio files on an event's `streams` and press **Play** to hear it. The **Issues** tab notes how many events have no sound yet.

- **Variety and limits:** each play picks one of the event's streams at random, never the same one twice in a row, and a pitch between `pitch_min` and `pitch_max`. `cooldown` skips asks that come too soon, and `max_voices` stops the oldest when one more would sound. `chance` lets an event sound only some of the times it is asked for, and `along` plays another with it: a grunt with some of the swings.
- **Where it sounds:** world sounds play where they happen (`positional`, `max_distance`) on the SFX bus; menu sounds play everywhere on the UI bus. The plugin adds the **Music**, **SFX** and **UI** buses when the project lacks them (each sends to Master at 0 dB), so the Options menu has a volume slider for each.
- **Sounds of their own:** an attack's `swing_sound` and `hit_sound`, and an enemy data's `hurt_sound` and `death_sound`, win over the bank's events. An enemy's data also has `state_sounds` (one for each of its states, and for each fight move by the name of its `animation`), `step_sound` and `call_sound`, what it says to itself now and then.
- **Sounds that go on:** a stream that loops lasts as long as what makes it: a wall slide, rising ground, a current, an enemy's charge. `MDSSfx.instance.play_loop(event, node)` does it from code.
- **An object, or a place:** `MDSSoundEmitter` under an object plays your events for its signals in place of the kit's, hums while it moves, or drips now and then where it stands.
- **Ambience:** an area's or a room's `ambience` (and `ambience_volume_db`) in the world plays on and on under the music (`MDSMusic`).
- **Steps:** give the run animation step sounds on its frames (`MDSAnimationClip.frame_sounds`, such as `{1: &"player_footstep", 5: &"player_footstep"}`); without them a step plays every `footstep_stride` px. Any animation can play sounds on its frames this way.
- **From code:** `MDSSfx.play(&"door", self)` or `MDSSfx.play(my_event, position)`. It does nothing when the game has no MDSSfx; `requested` reports every ask.
- **MCP:** `mds_catalog` lists the events (kind `sound_events`), `mds_gameplay_setup` makes the bank (`sound_bank`), `mds_sound_event_set` sets an event.

### Runtime debug keys

In debug builds, with the setting `metroidvania_developer_system/gameplay/debug_keys` on (`MDSGameplayDebug`):

| Key | Does |
| --- | --- |
| F1 | Overlay: the player's state, velocity, position and health, with every hitbox and hurtbox outlined |
| F2 | Grants every ability the world file names |
| F3 | Invulnerable on / off |
| F4 | Noclip on / off (move with the arrows or WASD) |
| F6 | Prints `get_save_data()` |
| F7 | 25% game speed on / off |

Teleporting is MDS's **Play from here**.

### Open world demo

`examples/open_world_demo/` is a 2.5D side-scroller under the sky, made by MDS's own generator.

- **Sunlit Meadows:** four wide Outdoor rooms in a row with no gates between them, walked as one long valley.
- **Under Hollow:** an S-shaped cave, reached through a hole in Meadow_02's ground.
- **Ridge Arena:** an Arena room past Meadow_04, with a Walker in it.

The game streams the rooms around the player (`stream_rooms`), with the daylight tileset, the Daylight 2.5D style and parallax hills. Open `game.tscn` and press **F6**.

![Meadow_01 of the open world demo](docs/open_world_demo.png)

`build_open_world_demo.gd` builds it again:

```
godot --headless --path . --script res://examples/open_world_demo/build_open_world_demo.gd
```

`tests/test_open_world_demo.gd` checks the route works both ways: across the meadows into the arena and back, and down into the Hollow and back up. It also checks that the next meadow is already loaded when the player walks in.

### Combat effects demo

`examples/combat_fx_demo/` is a Metroidvania world where every hit and every hurt throws coloured particles and plays its effects. It has two arenas, made with Generate cave's Arena style, and six enemies. Each enemy is set up in its inspector (**`MDSEnemy` > Hits and hurts**), with no code:

| Enemy | Its attacks | Particles when the player hits it |
|---|---|---|
| Ember Crawler | fire, gold-to-orange effects | embers in four fire colours, glow 1.5 |
| Prism Moth | pink effects | petals in five colours, glow 1.2 |
| Crystal Golem | earth, cyan effects | crystal shards in cyan, violet and pink, glow 2 |
| Storm Beetle | shock (the player electrocuted) | sparks of white, blue and gold, glow 2 |
| Ink Slime | poison | dark ink in three colours, no glow |
| Frost Eye (turret) | ice shots (the player frozen) | snowflakes in white and blues |

The player's own colours are set by `combat_colors.gd`, a node of the game scene, as your game might set them:
- its effects in gold, glowing at 1.4;
- the particles its blows throw off enemies that have no palette of their own;
- the heart shards it loses when hurt, in reds and white.

Open `game.tscn` and press **F6**. `build_combat_fx_demo.gd` builds it again, and `tests/test_combat_fx_demo.gd` plays it. In that test the player's blow throws the crawler's embers in their palette, and the crawler's touch throws the player's heart shards and bursts into fire.

![The player striking the Crystal Golem: crystal shards fly off it](docs/combat_fx_demo.png)

**`MDSEnemy`'s Hits and hurts** settings, for any enemy:
- `damage_type`: what its touch and its shots do;
- `attack_color` and `attack_glow`: their effects' colours;
- `hurt_particles`, `particle_palette` and `particle_glow`: what flies off it when it is hurt.

`style_attack(attack)` applies these to an attack of your own, so a custom enemy's shots match too.

### Boss moves demo

`examples/boss_moves_demo/` is a row of six arenas with one fight from `MDSMoveRecipes` in each: Swooper, Twins, Showman, Duelist, Possessed and Matriarch. Walking into a room starts its fight, and the gate on the right leads to the next one. Use it to judge how the recipes feel and to tune them.

Open `game.tscn` and press **F6**. `build_boss_moves_demo.gd` builds it again, and `tests/test_boss_moves_demo.gd` plays it.

### Combat styles demo

`examples/combat_styles_demo/` starts in a gallery with the enemy version of all twenty combat styles, then leads through an arena for each style's boss. Open `game.tscn` and press **F6**. `build_combat_styles_demo.gd` builds it again, and `tests/test_combat_styles_demo.gd` plays it.

### Gameplay demo

`examples/gameplay_demo/` is a 12-room, two-area world (Mossgrove and Sunken Gardens) with its game scene, `game.tscn`: get `double_jump` in Grove_03, beat the Warden in Grove_05, get `dash` in Grove_06 and the `red_key` in Gardens_02, pull the switch that lowers the bridge in Gardens_03, get `wall_jump` in Gardens_04 and reach the end of Gardens_05. Open `game.tscn` and press **F6**.

![Grove_02, Grove_07, Gardens_02 and Gardens_05](docs/gameplay_demo.png)

Its rooms were made with MDS's own tools: blocked out with straight-edged freeform shapes, then **Convert to freeform** and **Decorate freeform** with the Mossgrove pack (the Grove rooms) and the Sunken Gardens pack (the Gardens rooms). `build_gameplay_demo.gd` builds them again:

```
godot --headless --path . --script res://examples/gameplay_demo/build_gameplay_demo.gd
```

Every gate is reached by playing: Grove_02's high ledge needs the double jump, Grove_07's lava cavern is too low to jump in and needs the dash, and Gardens_05's shaft needs the wall jump. `tests/test_gameplay_demo.gd` plays the whole route with simulated input, the Warden fight included, and checks each of those obstacles can't be passed without its ability.

---

## Render pipeline (MDS-SRP)

A Unity-style scriptable render pipeline for 2D: glow, light shafts, heat haze and water
distortion, depth fog and film-like color grading, from a swappable **Look**
(`MDSPipelineAsset`) of ordered render passes. A world, an area or a room picks its Look in the
panel, and `MDSWorldGame` swaps it as the player walks between them: a luminous forest, then a
volcanic cave, then a flooded ruin, each with its own mood. Needs the Forward+ or Mobile renderer
(with Compatibility it stays off and the game draws as usual).

![The same glade without a pipeline, then with the default, spirit_forest, ember_depths, moonlit_caves and sunken_ruins Looks](docs/srp_looks.png)

- **Looks**: World settings > Presentation > **Look** (and **Render quality**), the Areas tab's
  **Look**, a room's **Look** in the Inspect tab. Ready-made: `default`, `spirit_forest`,
  `ember_depths`, `moonlit_caves`, `sunken_ruins`, `haunted_crypt`, `crisp_pixels`, or your own
  `MDSPipelineAsset` .tres. `none` turns it off for a room.
- **What glows**: anything on render layer 2 (Emissive): Scenes > **Rendering (MDS-SRP)** >
  Selection: glowing. Light-giving effects (light shafts, wisps, fireflies, embers, lava,
  lightning...) glow by themselves.
- **Nodes**: `MDSGodRaySource` (light shafts stream from it), `MDSDistortionMask` (heat haze,
  water ripple, a shockwave you `pulse()`), `MDSDepthLayer` (a Parallax2D fogged by its depth, in
  the Look's fog color), `MDSPipelineZone` (another Look while the player is inside).
- **The same menu** is in Project > Tools > MDS Rendering. Its changes undo with Ctrl+Z.
- **Room view**: the Layers section's render-layer filter shows what glows or bends the picture.
- **MCP**: `look` on a world (`settings`), an area or a room, `render_quality` on a world, and
  `mds_catalog` kind `render_looks`. Per-object glow and its masks, normal maps, a Look's glow
  and normal groups, quality and the graphics card have tools of their own (`mds_srp_object`,
  `mds_srp_look_groups`, `mds_srp_quality`, `mds_srp_gpu`).
- **Demo**: `examples/srp/srp_demo.tscn` (1-7 switch Looks, Tab turns the pipeline off, Space
  sends a shockwave).

Existing games need no changes: the world stays on render layer 1, where every node starts, and
the pipeline moves HUDs on CanvasLayers to the UI layer (20) itself. How it works, writing your own
pass, and troubleshooting: [`addons/MetroidvaniaDeveloperSystem/rendering/README.md`](addons/MetroidvaniaDeveloperSystem/rendering/README.md).

## MetSys mode

![MetSys mode: map on the left, room inspector on the right](docs/panel.png)

MetSys mode works on the map painted in the MetSys editor.

1. Open the **MetDevSys** tab. The map configured in MetSys Settings (`map_data_file`) loads automatically, and its room scenes are scanned in the background.
2. Click a room to inspect it; double-click to open its scene. Shift+click a second room to see the route between them.
3. Name rooms, set their type (boss, save, shop...), mark boss names and the abilities they grant in the **Inspect** tab.
4. Type the ability a door needs (for example `dash`) next to that exit.
5. Check the **Issues** tab.

What you type is saved to `MapData.mds.json` next to `MapData.txt`; MetSys' own file is never modified.

- **Exact room shapes.** Cells are grouped into rooms exactly like MetSys does it, so irregular rooms are drawn with their real outline and hit-tested per cell.
- **Doors.** Passages are gaps in the wall. Ability-gated doors show a colored lock, one-way doors an arrow, custom MetSys borders are orange, and a passage to nowhere is a red `?`.
- **Terrain silhouettes** from each room's TileMapLayers and static collision, or **live scene previews** (View menu).
- **Color modes:** MetSys colors, room type, area, progression, save distance, build status.
- **Right-click menu:** open scene, play from here, run the room scene, set start, route, link, pins, copy UID or cell.
- **Links** in the Inspector connect rooms MetSys can't: elevators, teleporters, layer transitions.
- **MetSys checks:** cells without a scene, unresolved UIDs, passages to nowhere, passages painted on one side, open edges, scenes split across regions, terrain outside the room's cells, empty cells, and scenes with a RoomInstance that aren't on the map (**Scan > Scan project folder**).

Mouse: wheel zooms, middle/right drag pans. Keys: `F` fits, `+`/`-` zoom, `Esc` clears.

---

## Shared features

### Progress tab
Randomizer-style progression from the start room (the first save room by default):

- **Spheres:** everything reachable with no abilities is sphere 0; the abilities found there unlock sphere 1, and so on.
- **Backtrack entries:** for each sphere, the exact door to go back to with the new ability.
- **Locked** rooms are never unlocked; **not connected** rooms have no path at all.
- **Abilities & keys:** where each is found and every door it opens. Select one to highlight it on the map.
- **Objectives:** each area's objective, where and in which sphere it can complete, in red when it never can.
- **Topology:** dead ends, chokepoints (rooms whose removal splits the map) and hubs.

### Issues tab
Clickable issues that jump to the room. Shared checks:

- **Progression:** locked and disconnected rooms, abilities required but never granted, abilities granted but never required, and objectives that can never complete.
- **Design:** bosses more than 2 rooms from a save point, rooms far from any save, and dead ends with no reward.
- **Geometry:** freeform shapes and collision polygons whose outline crosses itself, and objects that overlap.
- **Notes:** `todo` and `bug` pins, and TODO lines in room notes.

### Stats tab
Rooms, areas, bosses (with sphere and distance to a save), objectives and build status progress.

### Scene metadata
The scanner detects features by group and node name (whole words, so `Walking` never counts as a `king`):

- **Collectibles:** groups `collectible`, `item`, `pickup` (and plurals)
- **Enemies:** groups `enemy`, `monster`, `hostile`
- **Save points:** groups `save_point`, `savepoint`, `save`, `checkpoint`, `bench`, or names containing `savepoint`/`bench`/`checkpoint`
- **Bosses:** groups `boss`, `mini_boss`, or names with the words `boss`, `king`, `queen`, `lord`, `guardian`
- **Shops:** groups `shop`, `merchant`, `vendor`, `trader`, or those names
- **Teleporters:** groups `teleporter`, `warp`, `portal`, `fast_travel`, or those names (gate nodes are never counted as teleporters)

| Metadata | On | Meaning |
|---|---|---|
| `mds_grants` | pickup node | Abilities or keys given here, for example `"dash"` |
| `mds_requires` | gate or breakable wall near an exit | The closest exit needs these abilities |
| `mds_boss_name` | boss node | Marks and names the boss |
| `mds_room_type` | scene root | Overrides the inferred room type |
| `mds_to_room`, `mds_to_gate` | gate node (non-linear) | Where the gate leads, used by **Import from scene** |

### Play from here
**Play from here** runs the game starting in the chosen room: the Inspector button starts at the room's save point (or its middle), the right-click menu at the exact spot you clicked. No game code is needed for MetSys-style games:

It works the same in both modes:

1. The panel picks the **game scene** that hosts the room: a scene whose root script extends `MetSysGame`, has a `starting_map` property, or has a `load_room(path)` method. With one such scene per level, the one closest to the room in the file tree wins (for example `levels/level2/main/scene_main.tscn` for rooms in `levels/level2/`).
2. It runs a small launcher scene (not your main menu). For `starting_map` games it sets `starting_map` to the room and `custom_run = true` (the MetSys template's flag that stops a save file from moving you elsewhere) before switching to the game scene; for `load_room` games it calls `load_room(room)` once the game is running.
3. Once the room is loaded, the player (the game's `player`, the `player` group, or a node named `Player`) is placed at the chosen spot, using the loaded room's transform, so it's right whether your game puts rooms at the origin (MetSys) or at their world position (non-linear streaming).

A non-linear world played through a `MetSysGame` host only works if its rooms are also on the MetSys map, because `MetSysGame.load_room` reads MetSys' room data; non-linear games usually have their own `load_room`.

To force a host scene, set **Project Settings > metroidvania_developer_system/play_scene** (or **World settings > Play scene** in non-linear mode). With no game scene at all, the room scene runs on its own.

Games that load rooms their own way can add one method to the game scene's root script; the launcher then calls it and does nothing else:

```gdscript
func mds_play_from(request: Dictionary) -> void:
    await load_room(request.scene_path)
    player.position = request.position   # room-local position of the chosen spot
```

During such a run `MDSRuntime.active_request` holds the request (handy for skipping intros); in normal runs it's empty.

### Exports
**Export** writes to `res://mds_exports/`:

- **JSON:** map data and annotations (or the world), plus progression and the scan database
- **PNG:** the whole current layer at high resolution, with a sidecar `<png>.mdsmap.json` that says where its grid is, so **Import map image** reads it back exactly
- **Graphviz `.dot`:** the room graph clustered by area, with gated doors labeled and one-way doors as arrows (`dot -Tsvg map.dot -o map.svg`)
- **Markdown design document:** summary, progression, bosses, rooms by area, open issues
- **Game text to translate (.pot):** every text the player reads, the kit's and your game's, written to `res://locale/game_text.pot` (see [The game in the player's language](#the-game-in-the-players-language))

## MCP server: letting AI tools build with MDS

MDS can serve [MCP](https://modelcontextprotocol.io), so Claude Code and other AI tools can build worlds with it: rooms, gates, generated caves, enemies, checks. It is written in GDScript, so there is nothing else to install, and the editor doesn't serve it **until you turn it on**.

**Connect a client.** On a fresh clone, run this once so Godot knows the plugin's classes:

```bash
godot --headless --path . --import
```

Every client then runs one command, with absolute paths. The panel's **MCP** section has **Copy config**, filled in:

```bash
claude mcp add --transport stdio mds -- <GODOT> --headless --no-header --path <PROJECT> --script res://addons/MetroidvaniaDeveloperSystem/mcp/mds_mcp_main.gd
```

For a team, put `.mcp.json` at the project root, with the engine in the `GODOT4` environment variable:

```json
{
  "mcpServers": {
    "mds": {
      "command": "${GODOT4:-godot}",
      "args": ["--headless", "--no-header", "--path", "${CLAUDE_PROJECT_DIR:-.}",
               "--script", "res://addons/MetroidvaniaDeveloperSystem/mcp/mds_mcp_main.gd"]
    }
  }
}
```

Other MCP clients take the same command and arguments in their own config. So far it has only been tried with Claude Code.

**With the editor closed,** the command does the work itself. **With the editor open,** it depends on the panel's **MCP** section:

| In the editor | What the command does |
|---|---|
| **Let AI tools connect** on | Hands each request to the editor, which serves it on `127.0.0.1` from port 6590 and edits worlds open in the panel live. A client can also connect straight to the editor over HTTP: **Copy config > Direct to this editor**. That config holds the token, so never commit it |
| Off (the default) | Reads still work. Writes are refused with `editor_open_mcp_off`, so nothing changes behind the editor's back |

**What agents can do.** All of the plugin, with 110 tools. [docs/mcp_coverage.md](docs/mcp_coverage.md) lists each feature and the tool that does it, and what has no tool because it only changes how the panel looks.

- **Anything set up by exports:** `mds_class_list` and `mds_class_info` say what there is, `mds_resource_create` and `mds_node_add` make it: items, abilities, shops, dialogue, weather, cameras, moves, your own classes extending these. No server change is needed for a new export.
- **The map:** worlds, areas, rooms and gates, room notes, links, pins, layers, outlines, map images, and worlds from MetSys maps.
- **Rooms:** generating and painting, freeform shapes, Convert to freeform, Decorate freeform, Trace drawing, tile pieces, gameplay objects, tilesets. `mds_room_ascii` and `mds_room_preview` show a room.
- **Fights:** `mds_fight_get` and `mds_fight_edit`, through the document the Fight editor uses. With the editor, `mds_fight_live` says what a running fight is doing.
- **Checks and exports:** `mds_validate`, `mds_analysis`, `mds_room_check`, `mds_scene_scan`, `mds_export`.
- **MetSys mode:** `mds_metsys_get`, `mds_metsys_annotate`, `mds_metsys_check`, `mds_metsys_export`.
- **Playing:** with the editor and the `full` tier, `mds_play` and `mds_stop`.

`mds_batch` does many things as one step. Clients also get resources (`mds://worlds`, `mds://guide/objects`...) and prompts (`build_area`, `add_encounter`, `gated_progression`, `audit_world`, `combat_fx_pass`).

**What keeps your work safe:**

- **Tiers.** `read`, `author` (the default) and `full`, set in the panel, or with `-- --tier=read` after the command. Only `full` may change `project.godot`, and only `mds_gameplay_setup`, which adds the Gameplay Kit's input actions, layers and settings, and the sound bank.
- **Files.** Only inside `res://`, and never `addons/`, `.godot/`, `.git/` or `.github/`.
- **Undo.** Each tool call or batch can be undone with `mds_undo`, for as long as its files haven't changed since. The last 50 steps are kept in `.godot/mds_mcp/`, and a batch that fails puts its files back.
- **Unsaved scenes.** A scene with unsaved changes isn't written over: the tool refuses until you save it, or until the agent asks you and retries with `on_unsaved: "save_first"`. Godot 4.6 can't tell which open scenes have changes, so there **every open scene counts as unsaved**.
- **Removing** needs `confirm: true`. Generators leave painted rooms alone unless told otherwise.
- **The network.** The editor listens on `127.0.0.1` only, with a random token, and checks `Host` and `Origin`. Calls are logged in `.godot/mds_mcp/audit.log`.

No tool runs shell commands, and no value can be or hold a script. The one tool that runs code is `mds_play`, which starts your game: it needs the `full` tier and the editor. Loading a room still runs its `@tool` scripts, as opening it in the editor does, so only use this on projects you trust. Other programs running as you can read the token.

**If something goes wrong:**

| What you see | What to do |
|---|---|
| Every call says to import the project | Run the import above, once |
| `editor_open_mcp_off` | Turn MCP on in the panel, or close the editor. After a crash it clears by itself in about 10 seconds |
| `project_busy` | Another process is writing. Retry. A lock left by a killed process expires after a minute |
| `scene_has_unsaved_changes` | Save the scene in the editor. On 4.6, close it |
| The client gives up while connecting | Godot takes a few seconds to start, more on a slow disk. Raise the client's timeout (Claude Code: `MCP_TIMEOUT`) |
| You need the engine's errors | Add `-- --show-errors`, for a client that reads stderr. They are off because **a client that doesn't read stderr would freeze the server** |

Nothing autoloads the server, and its command refuses to run outside the editor's executable. To leave it out of exported games altogether, exclude `addons/MetroidvaniaDeveloperSystem/mcp/*`.

## Asset pack: Mossgrove

[`asset_packs/mossgrove`](asset_packs/mossgrove/README.md) is a painted-style starter pack for 32 px tiles:
- **Tiles:** four autotiling terrains (mossy stone, pale shell, dark crystal rock and a background cave wall) and 22 decorations tagged for MDS.
- **Characters:** a moth-masked hero with 8 animations, a crawler and a lantern moth.
- **Effects and props:** slash, spark and dust effects, plus props.
- **Backgrounds:** three 1920 x 1080 parallax layers.

It comes with a ready TileSet, SpriteFrames and a demo scene. Set it as the world's **Room tileset** and MDS's Generate cave and Auto-decorate paint rooms with it. The generator scripts are included, so you can recolor it or regenerate it.

![Mossgrove demo](asset_packs/mossgrove/preview/demo.png)

## Asset pack: Sunken Gardens

[`asset_packs/sunken_gardens`](asset_packs/sunken_gardens/README.md) is freeform terrain art, and a TileSet for tile-painted rooms (the Hybrid style's default tiles): garden limestone with flowering turf, one-way garden ledges, a sunken ruin for structures in the distance, deep ground for **Fill outside shape**, foreground leaf silhouettes, and 24 stamps (grass, flowers, ferns, moss, hanging ivy, leaves). Its demo room was built by MDS itself: a blockout of rectangles, then Convert to freeform, Decorate freeform and Fill outside shape with the pack's styles.

![Sunken Gardens demo](asset_packs/sunken_gardens/preview/demo.png)

## Asset pack: Painted Parallax

[`asset_packs/painted_parallax`](asset_packs/painted_parallax/README.md) is ten painted parallax backgrounds, each an `MDSParallaxBackground` scene of picture layers: a sky, a painted backdrop, two to five layers between, and (in nine of them) foreground strips along the room's top and bottom edges. Put one in a **Parallax** field (Areas tab, Inspect tab or World settings), for example `res://asset_packs/painted_parallax/backgrounds/04_fungal_grotto.tscn`.

![The ten Painted Parallax backgrounds](asset_packs/painted_parallax/preview/backgrounds.jpg)

## Designing a Hollow Knight-style world

- **Block out first.** Draw rooms (non-linear) or paint cells (MetSys), set their status to `blockout`, and use the *Build status* color mode to see what still needs art.
- **Draw rooms any shape.** Layout issues tell you when a scene's terrain no longer matches the map.
- **Gate with abilities, then check the order.** Put requirements on gates and grants on pickups. The Progress tab proves every area is reachable and lists every backtracking moment.
- **Bench before the boss.** The Save distance mode and the boss check keep runbacks short.
- **Reward dead ends.** Dead ends without an item, NPC or shortcut are flagged.
- **Name areas like a cartographer would.** Areas drive map colors, stats, and the in-game map's "bought the area map" reveal.
- **Use one-way transitions on purpose.** Drops and collapsing floors are fine; the Issues tab only asks you to confirm them.
- **Give each area a mood.** Weather set once on an area covers all its rooms: a dust storm over the wastes, rain on the surface, spores drifting in the caverns. Hazards like steam vents and lava pools go where the room needs them.
- **Leave notes on the map.** Pins (note / todo / secret / bug / idea) live in the data file and show up for the whole team.

## File structure

The repository:

```
addons/MetroidvaniaDeveloperSystem/  # the plugin (all you need)
addons/MetroidvaniaDeveloperSystem/mcp/  # the MCP server for AI tools (can be left out of exports)
asset_packs/mossgrove/               # optional art pack: tiles, characters, freeform styles, demos
asset_packs/sunken_gardens/          # optional art pack: freeform styles and stamps, a demo room
asset_packs/painted_parallax/        # optional art pack: ten painted MDSParallaxBackground scenes
examples/                            # a sample .mdsworld.json; srp/: the render pipeline demo
docs/                                # screenshots for this README, the store icon and the objects guide (not imported: .gdignore)
tests/                               # headless tests (not needed in your project)
.github/workflows/tests.yml          # CI: the tests on Godot 4.6.1 and 4.7.2, for every push and pull request
CHANGELOG.md                         # what changed in each version
project.godot                        # demo project with the plugin enabled
```

The tests run as scenes, so autoloads load; each exits with code 1 when a check fails. Import once first, so Godot knows every class:

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . res://tests/run_all.tscn
```

Run one test with its own scene (`res://tests/test_safe_save.tscn`), or pass a filter: `res://tests/run_all.tscn -- freeform`.

The GPU tests render real frames (the Looks, and a boss fight from the boss moves demo) and compare them with the pictures in `tests/gpu/golden/`. They need Vulkan; CI runs them on Mesa's software driver (lavapipe), which made the goldens:

```bash
xvfb-run godot --path . --rendering-driver vulkan --resolution 320x180 res://tests/gpu/run_gpu.tscn
xvfb-run godot --path . --rendering-driver vulkan --resolution 320x180 --fixed-fps 60 res://tests/gpu/run_gpu.tscn -- boss_fight
```

A small project made with 3.7.0 is kept in `tests/fixtures/mds25d_3_7_0`, to see that old projects go on working: `test_mds25d_old_project` compares its 3D rooms with what 3.7.0 built, the first line below compares their pictures, and the second opens it in the editor and runs it as a project of its own:

```sh
xvfb-run godot --path . --rendering-driver vulkan --resolution 640x360 --fixed-fps 60 res://tests/gpu/mds25d_rooms.tscn
tests/fixtures/mds25d_3_7_0/open_project.sh path/to/godot
```

The boss fight runs on its own, with every frame a sixtieth of a second, so it takes the same steps on each run; the first command skips it.

The plugin:

```
addons/MetroidvaniaDeveloperSystem/
├── plugin.cfg             # name, version (3.7.0), entry script
├── README.md, LICENSE     # a short guide and the license, shipped with the plugin
├── plugin.gd              # EditorPlugin: the MetDevSys main screen tab (or dock), scene-save hook
├── dock.gd / dock.tscn    # Mode host: switches between the two panels
├── metsys_panel.gd        # MDSMetSysPanel: MetSys mode
├── world_panel.gd         # MDSWorldPanel: non-linear mode
├── scene_scanner.gd       # MDSSceneScanner: features, gates, metadata, terrain (async)
├── mds_runtime.gd         # MDSRuntime: "Play from here" request (runtime)
├── play_here.gd           # MDSPlayHere: picks the host game scene, starts the launcher
├── core/
│   ├── map_model.gd       # MDSMapModel: MapData.txt parser, rooms, doors
│   ├── annotations.gd     # MDSAnnotations: MapData.mds.json
│   ├── legacy.gd          # MDSLegacy: reads the names from before 3.1 (idp_ metadata, .idpworld.json...)
│   ├── world.gd           # MDSWorld: .mdsworld.json (rooms, gates, areas, undo, runtime lookups)
│   ├── world_scene_tools.gd # MDSWorldSceneTools: place/create scenes, sync gates, fit rooms, combine merged rooms' scenes
│   ├── map_image_importer.gd # MDSMapImageImporter: a picture of a map to rooms, areas and doors
│   ├── area_generator.gd  # MDSAreaGenerator: area outlines (curves, slants, blocks) split into rooms with doors
│   ├── room_sketches.gd   # MDSRoomSketches: outlines drawn in the Full view, made rooms on the map
│   ├── area_tools.gd      # MDSAreaTools: areas as one piece (cells, outline, sliding, auto doors)
│   ├── dungeon_generator.gd     # MDSDungeonGenerator: a playable area from a plan, laid onto rooms
│   ├── progression_graph.gd     # MDSProgressionGraph: an area's plan (places, locks, grants), played to check it
│   ├── progression_generator.gd # MDSProgressionGenerator: plans for a style, items placed by assumed fill
│   ├── style_profile.gd   # MDSStyleProfile: how a generated area feels (Flowing, Interlocked and Screens presets)
│   ├── screen_rooms.gd    # MDSScreenRooms: the Screens cave style, rooms walled and filled screen by screen
│   ├── traversal.gd       # MDSTraversal: what each ability set can cross; gate honesty check
│   ├── room_painter.gd    # MDSRoomPainter: paints a room scene's tile layers, generates caves, spritesheets
│   ├── terrain_shapes.gd  # MDSTerrainShapes: rectangle, irregular and curved-side shape brushes
│   ├── tileset_factory.gd # MDSTilesetFactory: starter pixel-art "mossy cave" tileset
│   ├── graph.gd           # MDSGraph: mode-independent room graph
│   ├── analysis.gd        # MDSAnalysis: progression, save distance, topology, routes
│   ├── validator.gd       # MDSValidator: MetSys + shared checks
│   ├── world_validator.gd # MDSWorldValidator: non-linear checks
│   ├── sound_tools.gd     # MDSSoundTools: the project's sound bank, its events, the Issues note
│   ├── geometry.gd        # MDSGeometry: simple-outline test, untwisting, unions, simplification
│   ├── room_objects.gd    # MDSRoomObjects: a room's objects, their visual rects, protected areas
│   ├── room_check.gd      # MDSRoomCheck: physics checks of a room (gates, headroom, climbs)
│   ├── room_dressing.gd   # MDSRoomDressing: Fit props to floor, Declutter, overlapping objects
│   ├── freeform_converter.gd # MDSFreeformConverter: Convert to freeform
│   ├── notch_fill.gd      # MDSNotchFill: Fill outside shape
│   ├── freeform_decorator.gd # MDSFreeformDecorator: Decorate freeform
│   ├── shape_generators.gd # MDSShapeGenerators: column, broken arch, garden wall, mound, stalactites
│   ├── drawing_tracer.gd  # MDSDrawingTracer: Trace drawing (a picture's colors into freeform shapes, solid colors, tiles, or the picture itself)
│   ├── edge_band.gd       # MDSEdgeBand: band meshes for shader-skinned freeform shapes
│   └── exporters.gd       # MDSExporters: JSON, Graphviz, Markdown
├── nodes/
│   ├── mds_world_game.gd  # MDSWorldGame: non-linear game runtime (MetSysGame counterpart), saving at benches
│   ├── mds_room_camera.gd # MDSRoomCamera: irregular-room camera zones and transitions (Camera2D / Phantom Camera)
│   ├── mds_camera_director.gd # MDSCameraDirector: framing threats, reveals, punch-ins and focus in fights
│   ├── mds_freeform.gd    # MDSFreeform: curved freeform terrain (fill, edge strips, clumps, collision)
│   ├── mds_drawing.gd     # MDSDrawing: a picture kept as it is drawn, some colors cut out (Trace drawing)
│   ├── mds_freeform_style.gd # MDSFreeformStyle: a freeform shape's look (*.freeform.tres)
│   ├── mds_depth_25d.gd   # MDSDepth25D: 2.5D (extruded terrain, receding floors, light, shadows)
│   ├── mds_depth_style.gd # MDSDepthStyle: how MDSDepth25D looks
│   ├── mds_stamp_set.gd   # MDSStampSet: sprites placed freely by the Stamps tool (*.stamps.tres)
│   ├── mds_animated_prop.gd # MDSAnimatedProp: an animated tree, bush... placed by the Animated tool (*.animated.tres)
│   ├── mds_backdrop.gd    # MDSBackdrop: sky and distance planes (*.backdrop.tres)
│   ├── mds_backdrop_layer.gd # MDSBackdropLayer: one plane of a backdrop
│   ├── mds_backdrop_view.gd # MDSBackdropView: draws a backdrop off screen behind the room
│   ├── mds_gate.gd        # MDSGate: runtime room transition (touch or door, links, cinematics)
│   ├── mds_gate_barrier.gd # MDSGateBarrier: a gate shut until its requirements are met
│   ├── mds_area_title.gd  # MDSAreaTitle: the area's title card
│   ├── mds_music.gd       # MDSMusic: area music crossfades and boss music
│   ├── mds_sfx.gd         # MDSSfx: sound effects from an MDSSoundBank, hearing the kit by itself
│   ├── mds_objective_banner.gd # MDSObjectiveBanner: the area's objective
│   ├── mds_room_pictures.gd # MDSRoomPictures: cached pictures of rooms, made in the background
│   ├── mds_level_overview.gd # MDSLevelOverview: pull-back over the level (death screens, previews)
│   ├── mds_room_dresser.gd # MDSRoomDresser: fits and declutters rooms as they load
│   ├── mds_play_launcher.* # Boots the game scene in the chosen room
│   └── environment/
│       ├── mds_environment_effect.gd # MDSEnvironmentEffect: base of the effects (area, fades, forces)
│       ├── mds_environment.gd # MDSEnvironment: the effects, weather presets and specs, area weather and backgrounds
│       ├── mds_parallax_background.gd # MDSParallaxBackground: layers behind the room, presets
│       ├── mds_parallax_layer.gd # MDSParallaxLayer: one layer (shader-drawn or a picture)
│       ├── mds_animated_background.gd # MDSAnimatedBackground: soft animated backgrounds, 20 styles
│       ├── mds_creatures.gd # MDSCreatures: creature backgrounds for boss rooms, 20 kinds, lit by them
│       └── mds_*.gd       # MDSDustStorm, MDSRain, MDSLightning, MDSSnowfall, MDSFog, MDSEmbers,
│                          # MDSFireflies, MDSFallingLeaves, MDSLightShafts, MDSHeatHaze,
│                          # MDSSteamVent, MDSLava, MDSWaterfall, MDSHotWaterfall, MDSLavaFall, MDSRockfall, MDSWater, MDSBench, MDSMachineryBackground,
│                          # MDSSilkThreads, MDSWisps, MDSGnatSwarm, MDSDrips, MDSHangingMoss, MDSSwayingGrass,
│                          # MDSCobwebs, MDSVoidTendrils, MDSIncenseSmoke, MDSForgeSparks
├── rendering/             # MDS-SRP, the 2D render pipeline: MDSPipeline, Looks (MDSPipelineAsset,
│                          # presets/), passes (bloom, distortion, god rays, grade), compute shaders,
│                          # MDSGodRaySource, MDSDistortionMask, MDSDepthLayer, MDSPipelineZone; README.md
├── shaders/
│   ├── terrain_skin.*     # Example terrain skin shader and its fill and edge materials
│   ├── drawing_cutout.gdshader # MDSDrawing's cut-out of colors (a drawing's paper, other layers)
│   └── environment/       # The effects' shaders and mds_env.gdshaderinc (noise, soft edges); machinery_gothic / machinery_scifi
│                          # and machinery*.gdshaderinc draw the machinery backgrounds
├── ui/
│   ├── map_canvas.gd      # MDSMapCanvas: MetSys map
│   ├── world_canvas.gd    # MDSWorldCanvas: free-form world editor
│   ├── world_map_view.gd  # MDSWorldMapView: in-game map or minimap (benches found, the player)
│   ├── map_style.gd       # MDSMapStyle: tilesets (built-in, custom PNG, MetSys themes), glowing areas
│   ├── room_view.gd       # MDSRoomView: the Room view (actual view), the Full view, and their controls
│   ├── full_view_tools.gd # MDSFullViewTools: the Full view's tools (draw rooms, select and move them)
│   ├── side_panel.gd      # MDSSidePanel: the left tool panel (foldable sections)
│   ├── room_canvas.gd     # MDSRoomCanvas: room painting surface (own SubViewport)
│   ├── tile_palette.gd    # MDSTilePalette: spritesheet palette (pick, turn 0-360 degrees, mirror, solid, tag, make terrain)
│   ├── analysis_views.gd  # Progress / Issues / Stats tabs
│   ├── geometry_checker.gd # MDSGeometryChecker: the room checks, in the background
│   ├── convert_dialog.gd  # MDSConvertDialog: Convert to freeform options and preview
│   ├── decorate_dialog.gd # MDSDecorateDialog: Decorate options
│   ├── trace_dialog.gd    # MDSTraceDialog: Trace drawing options and preview
│   ├── area_generate_dialog.gd # MDSAreaGenerateDialog: Generate area options and preview
│   ├── map_import_dialog.gd # MDSMapImportDialog: Import map image options and preview
│   ├── merge_rooms_dialog.gd # MDSMergeRoomsDialog: Merge rooms options
│   ├── menu_theme_dialog.gd # MDSMenuThemeDialog: the menu themes, picking one and designing your own
│   └── ui_util.gd         # MDSUi: shared controls, dialogs that fit the screen
└── assets/                # Node icons (environment/: the effects')
```

The `core/` classes have no editor dependencies, so you can use them from tool scripts or CI. For example, fail a build when `MDSWorldValidator.run()` reports errors.

## Upgrading from 3.3

- `MDSWorldGame` now saves by default, and continues on start:
  - `save_file` is `user://mds_save.json`, written when the player rests on a bench;
  - `exploration_file` is `user://mds_exploration.json`;
  - `load_on_start` is on.
- A game that saved its own way keeps working: a save it loads first wins. To keep the old behaviour, clear both paths.
- `MDSWorldMapView` draws the benches found; turn off `show_save_points` to hide them.
- Waterfalls, hot water falls and lava falls now fall straight: there are no ragged sides, bulges or curving streaks any more.
- Tilesets made by older versions are rewritten when a room opens with them: the images embedded in them are packed, or moved to PNG files next to them in the editor (the starter atlas links to its `mds_cave_tileset.png`). Their tiles look the same.
- Room scenes saved by older versions may hold erased tiles as empty entries: saving the room in the Room view drops them.
- Animated backgrounds and creatures now drift with the camera at the pace `scroll_scale` says, whatever the view's size and zoom. In a view that isn't 648 px high, or with a zoomed camera, they move a little differently than before: at the right pace.
- `follow_camera` off now means fixed in the world on every background: animated backgrounds, creatures, parallax backgrounds and machinery. Before, it only kept them to their rectangle; inside it, they went on moving with the camera. Leave it on for a background that should follow the camera.
- A selected effect in the Room view resizes from eight handles. Its bottom-right corner no longer grows a steam vent both ways; drag a side for that side alone.

## Upgrading from 3.2

Nothing to change: settings, world files and scenes load as they are. The Room view gains the Place and Select tools, turning palette tiles and new ways to trace a drawing; rooms that use them get `Tiles` and `Pictures` nodes. See the [changelog](CHANGELOG.md).

## Upgrading from 3.1

The editor tab is now called **MetDevSys** (it was **Map Dev**). Nothing else changes: settings, world files and scenes load as they are. See the [changelog](CHANGELOG.md) for what's new.

## Upgrading from 3.0 (idp data to MDS)

In 3.1 the plugin's data traded its old `idp` names for `mds` too. Projects made before keep working: the old names are still read (by `MDSLegacy`, `core/legacy.gd`), and written with the new ones:

| Before 3.1 | Now | What happens to the old one |
|---|---|---|
| Metadata and groups `idp_stamp`, `idp_kind`, `idp_stands`, `idp_protected`, `idp_fixed`, `idp_scenery`, `idp_convert`, `idp_blockout`, `idp_gate`, `idp_grants`, `idp_requires`, `idp_boss_name`, `idp_room_type`, `idp_to_room`, `idp_to_gate`, `idp_object_id`, `idp_preview_skip`... | `mds_stamp`, `mds_kind`, `mds_stands`... | Read. The Room view renames them in the scenes it opens, so saving a room writes the new names (nodes of scenes instanced in it keep theirs) |
| The tile kind layer `idp_kind` | `mds_kind` | Used as it is: tagging adds no second layer |
| World files `*.idpworld.json`, format `idp_world` | `*.mdsworld.json`, format `mds_world` | Open as before. Saving writes format `mds_world` under the same file name |
| MetSys notes `MapData.idp.json` | `MapData.mds.json` | Read when there is no new file, then saved to the new one |
| Project settings `interactive_dev_panel/...` | `metroidvania_developer_system/...` | Moved when the plugin starts |
| Starter tileset `res://idp_tiles/idp_cave_tileset.tres` | `res://mds_tiles/mds_cave_tileset.tres` | Still used while the old one is there |
| Folders `idp_exports/`, `user://idp_room_pictures/`, `user://idp_play_request.json` | `mds_exports/`, `user://mds_room_pictures/`... | Not used (the pictures are made again) |
| Seeds of Convert to freeform and Decorate | `mds_convert_%d`, `mds_decor_%d` | The same seed gives a different variation than before |

Two things are not read under their old names, because your code checks them, not the plugin's: the `idp_preview` metadata on a room copied for a picture is now `mds_preview`, and a follower carried into another room has `mds_carried`. Update scripts that check them.

To move a whole project to the new names at once (rooms you never open in the Room view too), close it, back it up (or commit it), then run this in it and check the diff:

```bash
git grep -lE "metadata/idp_|\"idp_[a-z_]+\"|\.idpworld\.json|MapData\.idp\.json" -- "*.tscn" "*.tres" "*.gd" "*.json" "project.godot" | xargs sed -i -E "s#metadata/idp_#metadata/mds_#g; s/\"idp_([a-z_]+)\"/\"mds_\1\"/g; s/\.idpworld\.json/.mdsworld.json/g; s/MapData\.idp\.json/MapData.mds.json/g"
for f in $(git ls-files "*.idpworld.json"); do git mv "$f" "${f%.idpworld.json}.mdsworld.json"; done
```

## Upgrading from 2.x (IDP to MDS)

In 3.0 every class and node traded its old `IDP` prefix for `MDS`: `IDPWorldGame` is now `MDSWorldGame`, `IDPGate` is `MDSGate`, `IDPFreeformStyle` is `MDSFreeformStyle`, and so on. The script files followed (`nodes/idp_gate.gd` is now `nodes/mds_gate.gd`) and kept their `.uid` files.

- **Scenes and resources** that reference the scripts by uid load as they are. Ones that reference them by path only need the new paths.
- **Your scripts** that name the classes (`extends IDPWorldGame`, `is IDPGate`, `IDPMusic.instance`) need the new names.
- **Play from here** still works with a game root that implements `idp_play_from(request)`; `mds_play_from` is the new name.

Paths and names are one find and replace. Close the project, back it up (or commit it), copy in the new addon, then run this in your project and check the diff:

```bash
git grep -lE "IDP[A-Z]|nodes/idp_|idp_runtime|idp_play_launcher|_idp\.png|idp_play_from" -- "*.gd" "*.tscn" "*.tres" "*.cfg" | xargs sed -i -E "s/\bIDP([A-Z])/MDS\1/g; s#nodes/idp_#nodes/mds_#g; s/idp_runtime/mds_runtime/g; s/idp_play_launcher/mds_play_launcher/g; s/_idp\.png/_mds.png/g; s/\bidp_play_from\b/mds_play_from/g"
```

In 3.0 the data kept its `idp` names: world files (`*.idpworld.json`, `MapData.idp.json`), project settings (`interactive_dev_panel/...`), metadata and groups (`idp_stamp`, `idp_kind`, `idp_stands`...) and the folders the plugin writes. 3.1 renamed them too and still reads the old ones: see [Upgrading from 3.0](#upgrading-from-30-idp-data-to-mds).

## Upgrading from InteractiveDevPanel

Scenes and resources often reference the plugin's scripts by path only (`res://addons/InteractiveDevPanel/nodes/idp_gate.gd`), so they must point to the new folder before the old one goes. Otherwise Godot loads them without their gate, game or freeform scripts. After this, follow [Upgrading from 2.x](#upgrading-from-2x-idp-to-mds) too.

1. Close the project in Godot and back it up (or commit it).
2. In every `.tscn`, `.tres`, `.gd` and `.cfg` file and in `project.godot`, replace `res://addons/InteractiveDevPanel/` with `res://addons/MetroidvaniaDeveloperSystem/`. Use your editor's find and replace in files, or run `git grep -l "addons/InteractiveDevPanel" | xargs sed -i "s|addons/InteractiveDevPanel|addons/MetroidvaniaDeveloperSystem|g"`.
3. Delete `addons/InteractiveDevPanel/` and copy in `addons/MetroidvaniaDeveloperSystem/`.
4. Open the project and enable **Metroidvania Developer System** in **Project Settings > Plugins** if it isn't already.

The project settings (`interactive_dev_panel/...`) move to `metroidvania_developer_system/...` when the plugin starts, and old world files still load (see [Upgrading from 3.0](#upgrading-from-30-idp-data-to-mds)).

## Upgrading from 1.x

- The panel is now a main screen tab with two modes; set `metroidvania_developer_system/use_main_screen = false` to keep the dock.
- Room width and height fields are gone; MetSys mode takes the size from MetSys' `in_game_cell_size`.
- Scenes referenced by the map are scanned automatically. **Scan > Scan project folder** replaces **Open Project Folder**.
- The **Show** checkboxes control map markers; room list filtering is opt-in.
- `SceneScanner` is now `MDSSceneScanner`. `map_overlay.gd`, `draw_marker.gd` and `status_bar.gd` were replaced.
- Interior edges of multi-cell rooms are no longer drawn as passages.

## License

MIT, see [LICENSE](LICENSE). The Mossgrove asset pack is under the same license. The menu themes' fonts are under the SIL Open Font License 1.1, each with its license beside it.
