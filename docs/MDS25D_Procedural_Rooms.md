# Procedural 2.5D rooms: a guide

MDS 2.5D builds each room's 3D from the room you painted in 2D. This guide covers what was added for that in eight
phases (0 to 7), and how to use it in a game, from a first biome to a shipped build. The
[MDS 2.5D README](../addons/MDS25D/README.md) has every setting; this is the way through them.

- [The idea](#the-idea)
- [The phases at a glance](#the-phases-at-a-glance)
- [Using it in a game](#using-it-in-a-game)
- [Each phase in detail](#each-phase-in-detail)
- [In code](#in-code)
- [Files and world values](#files-and-world-values)
- [Existing projects](#existing-projects)
- [When something looks wrong](#when-something-looks-wrong)
- [Limits](#limits)

## The idea

You paint a room in 2D. The 2D room keeps all the physics: the player, enemies and platforms work as in any MDS game.
MDS 2.5D reads the room's collision and builds blocks from it, and a **room kit** dresses those with ledges, pillars, arches,
trees or rocks. Nothing the kit makes collides, so decoration can never change how a room plays.

![The same room with no biome, and with each of the six](mds25d_biomes.png)

*One room: with no biome, then Sandstone, Castle, Temple, Forest, Cave and Ruins.*

Words used here:

| Word | Meaning |
|---|---|
| Room style (`MDS25DRoomStyle`) | How deep the ground is, its colors, the back wall. Holds a kit. |
| Room kit (`MDS25DRoomKit`) | What dresses the room, and its settings. |
| Rule (`MDS25DRule`) | One step of a kit: ledges, arches, scattered rocks... |
| Biome (`MDS25DBiome`) | A ready-made room style with its kit. |
| Piece | One thing a rule made: a pillar, a tree. |

## The phases at a glance

| Phase | What it gives you | Where |
|---|---|---|
| 0. Baseline | A project from version 3.7.0 kept in the tests, so updates can be compared with it | `tests/fixtures/mds25d_3_7_0/` |
| 1. Rules | Kit steps that can be left out, reordered, or joined by your own | `MDS25DRoomKit.rules` |
| 2. Shared context | Rules know the room's floors, walls and ceilings, and what other rules built | `MDS25DBuildContext` |
| 3. Seeds | Changing one rule leaves what the others picked at random alone | `separate_seeds`, `seed_offset` |
| 4. A look for each place | Each room, area or world can have its own style | world value `room_style_3d` |
| 5. Scattering | Trees, rocks, grass or your scenes strewn over surfaces | `MDS25DScatterRule` |
| 6. Hand edits and baking | Change single pieces; save a finished room as a scene | dock, `pieces_3d`, `scene_3d` |
| 7. No 3D knowledge needed | A gallery of six biomes with simple controls | 2.5D dock |

Phase 7 was built before phase 6, so hand edits and baking are part of its dock.

## Using it in a game

### 1. Turn it on

Copy `addons/MetroidvaniaDeveloperSystem/` and `addons/MDS25D/` into your project and enable both under **Project > Project
Settings > Plugins**. [Your first 2.5D room](../addons/MDS25D/README.md#your-first-25d-room) goes from an empty project to
a playable room, click by click. To look at a finished example, open `examples/biomes_demo/game.tscn` and press **F6**.

### 2. Play the 2D first

Paint the rooms and play them until they are fun. Everything after this step is looks, and follows the 2D when you change
it.

### 3. Give each area a biome

Open a room in the 2D editor. In the 2.5D dock choose what the biome is for (this room, its area, the whole world), then
click a picture. A good order:

1. **The whole world:** the look most rooms share.
2. **Each area:** its own look, so that players know where they are.
3. **Single rooms:** a boss hall or a shrine that stands out.

A room's own look wins over its area's, and an area's over the world's. Then move **Density**, **Ruins** and **Haze**, pick a **Main
color**, and click **Shuffle** until you like it.

### 4. Tick Play in 3D

It sets `view_25d` and `view_25d_from_start` in the world, and the game is drawn in 3D however it is started. To
have only one game scene in 3D, leave it off and add an `MDS25DView` under that scene's `MDSWorldGame`.

### 5. Touch up the rooms that matter

![A room before and after changing a few pieces](mds25d_piece_edits.png)

<img src="mds25d_dock.png" alt="The 2.5D dock with a tree picked" width="380" align="right">

Click a piece in the dock's picture to move, turn, lean, resize, hide or swap it. Some habits help:

- **Settle the biome first.** Shuffle moves scattered pieces, and the change to one that isn't made any more has nothing to
  act on.
- **Lock** a piece to keep it through Shuffle, another seed or another biome.
- **Read the lines at the bottom of the dock.** A change whose ground has gone is listed there with the reason. It is kept, and
  works again when its piece is back.
- **Reset piece** puts one back as it was made, and Ctrl+Z takes back any step.

### 6. Bake the finished rooms

**Bake** saves a room's 3D as a scene, which the game loads instead of building it. In the biomes demo that took about 1 to
1.5 ms a room, against 36 to 59 ms to build it (measured in a virtual machine; your times will differ, the
proportion is the point). It doesn't change how fast the room is drawn once it is there.

- Baking is optional. Do it late, for rooms that take long to build.
- After a change to the room, its biome or its pieces, the dock says that the bake is out of date. The game shows the
  old one until you click **Bake again**.
- Don't bake a room whose look changes during the game: a baked room keeps the look it was baked with.

[A script below](#bake-every-room) bakes every room at once.

### 7. Export

Nothing special is needed. With Godot's default **Export all resources**, the styles, piece files and baked scenes go
into the build. If you export **selected** scenes or resources instead, add the `biomes/`, `pieces/` and `baked/` folders yourself:
the world file names them by path, which Godot doesn't follow. Commit those three folders with your project.

## Each phase in detail

### Phase 0: a baseline to compare with

A small project made with 3.7.0 (a world, rooms, a custom kit, a room with its own 3D scene, a script that extends
the kit) is kept in the tests. `test_mds25d_old_project` checks that it is built as it was, and
`tests/fixtures/mds25d_3_7_0/open_project.sh path/to/godot` opens and runs it as a project of its own. For your game
it means that updates are checked against projects like yours.

### Phase 1: a kit's rules

A kit works in steps: borders, ledges, supports, arcade, ruins. With `rules` empty it runs those five. Give it a list to choose:

```gdscript
var kit := MDS25DRoomKit.preset("castle")
kit.rules = MDS25DRoomKit.built_in_rules()
kit.rules[3].enabled = false # no arcade
```

A step of your own is a script that extends `MDS25DRule` with an `apply()`. The
[README has one that hangs lanterns](../addons/MDS25D/README.md#what-the-view-does), under *A kit's rules*. Begin the script with `@tool` so
the dock runs it too.

### Phase 2: what rules share

`apply()` is given an `MDS25DBuildContext`. It finds the room's `top_edges()`, `wall_edges()` and `ceiling_edges()` once for all rules. A rule can
leave results for later ones (`publish()`, `result()`), keep a place free (`reserve()`, `is_free()`), and ask where doors and
benches are (`objects()`). Use it to put things where they belong: a banner on each pillar, vines on each ceiling.

### Phase 3: seeds that don't disturb each other

With `separate_seeds` on, each rule picks at random on its own, so turning the ledges off leaves the ruins where they were.
`seed_offset` shuffles one rule alone. It is off by default, because turning it on moves things once. Turn it on for new kits
you mean to adjust for a while.

### Phase 4: a look for each place

`room_style_3d` on a room, an area or the world names a room style file. The dock writes it for you; use it
yourself to share one style file between areas, or between worlds. A file that can't be used gives a warning, and
the next one in the order room, area, world, view is used.

### Phase 5: scattering

`MDS25DScatterRule` strews built-in props or your own scenes over floors, walls and ceilings, or behind the room. Pieces keep off
doors, benches, hazards and pickups, and stay behind where the player walks unless `in_front` is on. Pieces made only of
meshes are drawn many at once and are cheap. Those with scripts, animations or lights are nodes of their own, so keep them few.

### Phase 6: hand edits and baking

See steps 5 and 6 above, and [Changing single pieces](../addons/MDS25D/README.md#changing-single-pieces) and [Baking a
room](../addons/MDS25D/README.md#baking-a-room) for the rules they follow. Two promises: a change is never dropped
silently, and a scene you made or edited yourself is never overwritten.

### Phase 7: the dock

The gallery, its simple controls, undo for each click, **Play in 3D**, and plain lines on what to know about the room (a platform too high for
pillars, a model that is too heavy). See [Biomes](../addons/MDS25D/README.md#biomes).

## In code

### Make a style and give it to an area

```gdscript
var style := MDS25DBiome.make("forest") # sandstone, castle, temple, forest, cave, ruins
MDS25DBiome.set_density(style, 0.5)
MDS25DBiome.set_haze(style, 0.4)
MDS25DBiome.set_main_color(style, Color("7a5c9e"))
style.kit.separate_seeds = true
style.kit.seed = 12
style.kit.ledges = false
ResourceSaver.save(style, "res://night_wood.tres")

var world := MDSWorld.load_world("res://my_world.mdsworld.json")
world.set_area_value("Woods", "room_style_3d", "res://night_wood.tres")
world.save()
```

Saving the world from a script while the editor has it open can lose changes on one side. Close the
editor first, or use the dock or the MCP tools.

### Change an area's look during the game

The wood withers when a boss falls:

```gdscript
func wither(game: MDSWorldGame) -> void:
	game.world.set_area_value("Woods", "room_style_3d", "res://withered_wood.tres")
	MDS25DView.find(get_tree()).rebuild_rooms()
```

This lasts until the game is closed; when a save is loaded, do it again from your story flag. Rooms are built during that
frame, so do it behind a fade or a flash. Leave rooms that change like this unbaked.

### Bake every room

Save as `res://bake_rooms.gd`, set `WORLD`, and run it with the editor closed:

```gdscript
extends SceneTree
## Bakes every room that can be baked.
const WORLD := "res://my_world.mdsworld.json"

func _initialize() -> void:
	var world := MDSWorld.load_world(WORLD)
	for id: String in world.get_room_ids():
		var scene := load(world.get_scene_path(id)) as PackedScene
		if not scene:
			continue
		var room := scene.instantiate() as Node2D
		var why := MDS25DRoomBake.refusal(world, id, room)
		if not why.is_empty():
			print(id, ": ", why)
		elif MDS25DRoomFiles.bake(world, id, room).is_empty():
			printerr(id, ": could not be saved")
		else:
			print(id, ": baked")
		room.free()
	world.save()
	quit()
```

```
godot --headless --path . --script res://bake_rooms.gd
```

Rooms it can't bake (no biome, no ground, a 3D scene of your own) are named with the reason and left as they are.

### With the MCP server

AI tools can do the same as the dock: `mds25d_biome`, `mds25d_room_kit` (`rules`, `separate_seeds`), `mds25d_place_style`,
`mds25d_room_pieces` and `mds25d_room_bake`. See [MCP tools](../addons/MDS25D/README.md#mcp-tools).

## Files and world values

| Folder beside the world | Holds | Named by |
|---|---|---|
| `biomes/` | the style of each room, area or world | `room_style_3d` (room, area, world) |
| `pieces/` | the hand edits of each room | `pieces_3d` (room) |
| `baked/` | baked rooms | `scene_3d` (room) |

`scene_3d` is also where a 3D scene you made yourself goes. A room shows one or the other.

## Existing projects

Nothing changes until you choose something. Projects from 3.7.0 open and look as they did: the tests compare its rooms with
that version's. Kits you saved keep their look, a script that extends `MDS25DRoomKit` and overrides `dress()` is
called as before, and no file of yours is rewritten when a project opens. Games drawn in 2D aren't affected.

Everything is supported on Godot 4.6.1 and 4.7.2.

## When something looks wrong

| You see | Do this |
|---|---|
| The game is still flat | Tick **Play in 3D** in the dock. |
| The biome doesn't show in one room | The room has a 3D scene of its own, or a look of its own that wins over its area's. The dock says which. |
| A change to the room doesn't show in the game | The room is baked. **Bake again** or **Unbake** it. |
| Your change to a tree has gone after Shuffle | Take back the Shuffle with Ctrl+Z, **Lock** the tree, and shuffle again. |
| Clicking a piece does nothing | The room is baked: **Unbake** it, or untick **Room's 3D scene**. |
| **Bake** says no | It tells why. Most often the room has no biome: give it, its area or the world one. |
| The room you see differs between the dock and the game | The style is set only on the game's `MDS25DView`, which the dock can't know. Name it with `room_style_3d`. |
| Ruins moved after turning on `separate_seeds` | They do that once. Pick a `seed` you like. |

## Limits

- Pieces are decoration: they never collide. Paint anything the player should touch in the 2D room.
- A kit that overrides `dress()` offers no pieces to pick; its rooms can still be baked.
- A bake fits one number of pixels per metre and one bend. Where it doesn't fit, the room is built instead.
- There is no visual rule editor: rules are set in the Inspector, in code or with the MCP tools.
