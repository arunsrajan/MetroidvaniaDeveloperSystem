# MDS 2.5D

A second add-on beside the Metroidvania Developer System: the game still plays in 2D (MDS's
movement, combat, collision, rooms, gates, saving and map, all unchanged) and is drawn in 3D.

Needs the Metroidvania Developer System in `addons/MetroidvaniaDeveloperSystem/`.

[Procedural 2.5D rooms: a guide](../../docs/MDS25D_Procedural_Rooms.md) goes through biomes, kits, hand edits and baking
from a first room to a finished game.

## Try it

- `examples/biomes_demo/game.tscn`: a small world of two areas, each in one of the starter biomes, a
  forest and a cave. Its rooms are plain rectangles in 2D.
- `examples/mds25d_demo/game.tscn`: the gameplay demo with an `MDS25DView` added.

## Your first 2.5D room

From an empty project to a room you can play in 3D, with no 3D program and no code.

1. **Turn the add-ons on.** Copy `addons/MetroidvaniaDeveloperSystem/` and `addons/MDS25D/` into your
   project's `addons/` folder. In **Project > Project Settings > Plugins**, enable **Metroidvania
   Developer System**, then **MDS 2.5D**.
2. **Make a world.** Open the **MetDevSys** tab at the top. In the world picker, choose **New world...**
   and save it.
3. **Draw a room.** Pick the **Room** tool (`R`) and drag a rectangle on the map.
4. **Block it out.** With the room selected, click **Paint room**. Choose the **Terrain** brush and paint a floor, two
   walls and a few steps to jump on. **Shape** has rectangles, which are quicker than the brush. A
   jump reaches about 90 px high, nearly three tiles. Click **Save**.
5. **Open the room.** Double-click it on the map, then click **2D** at the top of the editor.
6. **Pick a biome.** The 2.5D dock (its tab reads **2_5D**, on the right) shows your room in 3D. Click
   a picture in its gallery, **Forest** say.
7. **Make it yours.** Move **Density**, **Ruins** and **Haze**, pick a **Main color**, and click **Shuffle**
   until you like where things stand. **Ctrl+Z** takes any step back.
8. **Turn the game 3D.** Tick **Play in 3D** in the dock.
9. **Play.** Back in the **MetDevSys** tab, choose **Scenes > Create game scene...** and click **Create**, then
   press **F6**. Arrow keys move, **Z** jumps.

If something doesn't look right, read the lines at the bottom of the dock's **Biome** part: they say, for
example, that a platform is too high up for pillars. The next section tells what each control does.

## Biomes

The **Biome** part of the 2.5D dock gives a place a complete look with one click. Six come with the add-on, made
from built-in shapes: **Sandstone**, **Castle**, **Temple** (the room kit's presets), **Forest**, **Cave** and
**Ruins**.

- **What it is for:** the list over the gallery says whether you are changing this room, its area or the whole
  world. A room's own biome wins over its area's, and an area's over the world's. **None** takes the
  place's own away.
- **Controls:** **Density** (how much grows and lies about; off for biomes that scatter nothing), **Ruins** (broken
  stone far behind), **Haze**, **Main color** (the shades around it go with it) and **Shuffle**. **Advanced** has
  the ledges, pillars, arches, rock, ground depth and haze color, and a button that opens the rest in the
  Inspector.
- **Play in 3D** makes the game show the world in 3D however it is started. It sets the world settings `view_25d`
  and `view_25d_from_start`. A world with `view_25d` alone, as before, is in 3D when its game scene is opened
  from another scene, such as a title screen or Play from here, and flat when the project starts with it.
- **Files:** each place gets one of its own, `biomes/<world>_<place>.tres` beside the world file, named in the
  world as `room_style_3d`. A room style you made yourself is never written: changing a control then makes a copy
  for that place.
- **Undo:** each click is one step for Ctrl+Z. If a biome's file was changed elsewhere since, undo leaves the file as it is
  and says so.
- **What it tells you:** platforms with no ground below them for pillars, a model that is too heavy, a room whose
  own 3D scene hides its biome, a missing file.

In code, `MDS25DBiome.make("forest")` gives the `MDS25DRoomStyle`, and `MDS25DRoomChecks.check()` the lines about a
room. The gallery's pictures are taken by `tools/make_biome_icons.tscn`.

## Changing single pieces

Most of a room can come from its biome while one pillar or tree is as you want it. In the 2.5D dock, click a piece
in the picture: a frame shows it, and its controls appear under the biome's.

- **Move, turn, lean, size:** type or drag the numbers. **Show** puts another thing in its place, a built-in prop or
  a 3D scene of yours. **Hide** leaves it out.
- **Lock** keeps it as it looks now, where it is, whatever **Shuffle**, another seed or another biome make. What they
  scatter keeps off it.
- **Reset piece** puts it back as it was made. Ctrl+Z takes back each step.

A change stays on its piece when the room is built again. The piece is known by the rule that makes it and where it
stands on which 2D node, so changing the room elsewhere, or moving the whole platform, keeps it. When the ground under
it goes, or the biome makes nothing there any more, the change is **lost, not deleted**: the dock lists it and says
why, the game prints a warning, and it works again when its piece is back. Shuffle moves scattered pieces, so
lock the ones you changed first.

The changes are in a file for each room, `pieces/<world>_<room>.tres` (`MDS25DRoomEdits`), named by the room value
`pieces_3d`. Like the rest, they never collide: the 2D room keeps the physics. A rule of your own can
offer its pieces with `MDS25DBuildContext.piece()`; a kit that replaces `dress()` has none.

## Baking a room

**Bake** in the 2.5D dock saves the room's 3D to `baked/<world>_<room>.tscn` and sets the room value `scene_3d` to
it, so the game loads it instead of building it. It looks the same. **Unbake** builds the room again and keeps the file.

- **When it is out of date:** change the room, its biome, its pieces or the pixels per metre, and the dock says the bake
  is out of date. The game goes on showing the old one until you click **Bake again**.
- **To change a baked room,** Unbake it, or untick **Room's 3D scene** to see it live, then bake again.
- **Your own files are safe.** A 3D scene you made is never written, and a room that shows one can't be baked. A
  baked file you edited by hand counts as yours: the next bake goes in a new file beside it.
- **What is in it:** the ground, the kit's pieces and the back wall. Props, objects, lights and water are added by the
  view, as they are for every room.
- **Tilt, rings and depth paths** come out right: the camera's tilt isn't baked in, the ring or path is. Where a bake can't be
  right (shown at other pixels per metre, or bent another way as the neighbour of a room with a path), the
  view builds the room from its 2D.
- **It says no** to a room that isn't in the world, has no ground or size there, or has no biome or `room_style_3d` of
  its own, its area's or the world's: a style set only on the game's `MDS25DView` isn't known in the editor.

## Use it in a game

- **One game scene:** add an `MDS25DView` node as a child of your `MDSWorldGame`.
- **Every game of a world:** enable the add-on (Project Settings > Plugins > MDS 2.5D) and set the
  world setting `view_25d` to `true`. The add-on's `MDS25D` autoload then gives the game a view.
  `view_25d_projection` (`perspective` or `orthographic`), `view_25d_tilt` and `view_25d_angle`
  (degrees) and `view_25d_ppm` (pixels to a metre) tune it.

## What the view does

- **Camera:** `MDS25DCamera` follows the 2D camera every frame (position, zoom and turn), so the 3D
  play plane is exactly where the 2D world is drawn. 64 px is 1 m by default.
  - **Perspective** (the default): `view_angle` is the field of view (degrees); a small angle looks
    nearly flat, a large one shows more depth.
  - **Orthographic** (`projection`, world setting `view_25d_projection` = `"orthographic"`): no
    perspective, the classic 2.5D side view. `tilt` (degrees, world setting `view_25d_tilt`) looks
    down on the play plane so the tops of the ground show; the plane is stretched by 1/cos(tilt) so
    the 2D and 3D still line up pixel for pixel. `MDS25DView.set_projection()` changes it in play.
- **Rooms:** each room's 3D is built from what collides in it (`MDS25DRoomBuilder`): solid
  freeform shapes, platforms, tile layers and static bodies become blocks with lighter tops, with a
  wall behind (`MDS25DRoomStyle`). The 2D ground is faded out but still collides. A room can use a
  hand-made 3D scene instead: pick it in the World panel's **Inspect tab > Scene 3D** (its **...**
  button opens a file dialog; a `.tscn`, `.glb`, `.gltf`, `.blend` or `.fbx` dropped from the
  FileSystem dock works too; empty builds the room from collision again), or set the room value
  `scene_3d` in the world file or with `mds25d_room_scene`.
- **Collision from the 3D scene:** the player still walks on the room's 2D collision. **Make
  collision** in the 2.5D dock (or `mds25d_room_collision`) makes it from the room's 3D scene: the
  scene is cut at the play plane, and what crosses it becomes ground, one `StaticBody2D` named
  `MeshCollision` in the room's scene, in place of the last one made (`MDS25DMeshCollision`). It
  cuts the scene's collision shapes when it has any (from Blender, objects named with `-col`,
  `-colonly` or `-convcol`, which Godot imports as collision), else its meshes as drawn; pieces
  that overlap or touch become one, and a cave carved into rock stays open. A piece whose name holds
  `platform` or `oneway` becomes a one-way platform. Scenery behind or in front of the play plane
  makes no collision, and a mesh that isn't closed (a single face) is left out. Edit the result like
  any collision, and make it again after changing the model.
- **Animations in the room's 3D scene:** the clips made in a room's own 3D scene (a `.glb` or
  `.gltf` exported from Blender with its animations: a turning water wheel, swaying vines, a
  swinging lantern, a gate) play as the room loads, all at once, looping (`MDS25DSceneAnimations`).
  Blender puts every action in one AnimationPlayer, which plays one clip at a time; each clip gets
  a player of its own, and leaves out the parts it only holds still (the rest pose Blender writes
  into every clip for the parts the other clips move). The World panel's **Inspect tab** has
  **3D animations: Play** and **3D anim speed** for the room; the 2.5D dock plays them too
  (**Animate**) and its **Animations** button lists the clips, to set one by one whether it plays
  as the room loads, loops, how fast, and a story **flag** that plays it: set (an `MDSSwitch`, or
  `MDSGameplay.set_flag()`), it plays forward, a gate opening; cleared, it plays back; a flag
  already set when the room loads shows the clip at its end. All of it is the room value
  `scene_3d_animations` (`{"play": true, "speed": 1.0, "clips": {"GateOpen": {"flag": "mill_lever"},
  "WheelSpin": {"speed": 0.5}}}`), also set with `mds25d_room_animations`. On the view,
  `room_animations` (off: they wait for game code), `animation_speed` and `animations_paused`
  cover every room, and the turning props (`MDS25DProp.spin`) with them. From game code:
  `MDS25DView.find(get_tree()).animations().play("GateOpen")` (the room the player is in, or
  `animations("Mill_01")`), and `pause()`, `resume()`, `stop()`, `play_backwards()`, `seek()`,
  `speed`, `set_clip_speed()`, `set_loop()`, the signal `clip_finished`; `play_animation()` and
  `stop_animation()` on the view are short ways. A prop's own scene plays its clips too
  (`MDS25DProp.animations`, `animation_speed`; a scatter's copies start at different points).
  **Flags in more detail:** `"level>=2"` or `"level=1"` compares a flag that counts, `"!arch_mended"`
  is one not set, and commas ask for several: `"bell_rung, !arch_mended"` plays an arch's fall when
  the bell is rung, and plays it back when the arch is mended. `"once": true` plays a clip each time
  its flag is set and never back (a gong that is struck). **Dials:** with `"steps"` a clip
  doesn't play but stands where its flag's number says, and goes there when it changes:
  `{"Hand": {"flag": "hour", "steps": 12, "loop": true}}` is a clock hand an `MDSSwitch` in Mode
  CYCLE turns, going the short way round; without `"loop"` 0 is the clip's start and `"steps"` its
  end (a gauge, a sluice). `"start"` is the number before the flag is first set.
  **Sound:** each clip can make its own sound in the same room value, heard in 3D from the part it
  moves: `"sound"` is a sound file (`res://...`) or a built-in one (`spikes`, `thorns`, `saw`,
  `laser`, `flame`, `crusher`, `electric`). It plays over and over while a looping clip plays (a
  water wheel creaking) and stops when it stops or is paused; a clip that doesn't loop plays it
  once each time it starts, forward or back (a gate opening and closing). `"hit_sound"` plays at
  `"hit_times"` (seconds into the clip): a hammer landing. `"sound_volume_db"` (-6),
  `"sound_range"` (m, 30), `"sound_at"` (another part) and `"sound_follows_speed"` (true: a faster
  clip sounds higher) tune it, and nothing plays while a room made ahead of time is hidden:
  `{"clips": {"Hammer": {"sound": "res://sfx/creak.ogg", "hit_sound": "crusher", "hit_times": [0.4]}}}`.
  This works for any model Godot imports: .glb, .gltf, .fbx, .blend.
  **Each object on its own:** a clip often moves many things at once, because Blender bakes every
  object into the clip it was animated in (three clockworks, two hourglasses). `"parts"` gives an
  object, by its node name (`*` for any ending), settings of its own, any a clip can have: it is
  taken out of its clip into a clip of its own, named as the object, that plays, loops, speeds,
  follows a flag and sounds as it says, else as its clip. `"reverse"` plays a clip or an object
  backwards and `"offset"` starts it that many seconds in:
  `{"parts": {"Clock2": {"speed": 0.5, "reverse": true}, "Hourglass*": {"offset": 1.2}, "Clock3": {"flag": "clock_fixed"}}}`.
  `mds25d_room_animations` lists what each clip moves (`parts`) and sets them; from game code,
  `animations().play("Clock2")`, `set_clip_speed("Clock2", 2.0)`, `set_reverse("Clock2", false)`.
- **Platforms and hazards moved by a clip:** put an `MDS25DClipBodies` in a room, and under it an
  `MDSPlatform`, an `MDSHazard` or any 2D node named as a part of the room's own 3D scene
  (`Mover1`, `Saw1`): each goes where its part goes in the clip named `clip` (`Traps`), every physics
  frame, and the 3D is held to the same clock, so moving platforms, saws, swinging blades and
  crushers animated in Blender are ridden and hurt just where they are seen, whatever speed the
  room's other animations play at. A part's origin is the middle of its body, and its place is keyed
  in the clip itself. Hazards named in `pop_up` (`Spikes*`) stay where they are placed and hurt only
  while their part is within `pop_reach` px of there. They make their "on" sound as they come out
  and their "off" sound as they go in, and they follow the hazard's `control` (TIMED, FLAG, MANUAL):
  while it is off, their part is held in, in 3D too, and they don't hurt. Every other hazard under
  it follows its switch too: off, its part (and the parts under it, a saw's blade) stops where it
  is, in 3D as well, and goes on from there when it comes back on; a laser, fire jet or electric
  fence (by its `look`) also goes dark. Each hazard sounds as `MDSHazard` says. `parts` gives
  single parts, platforms and hazards alike, settings of their own by name (`*` for any ending):
  `speed`, `reverse` (a platform going the other way round its path), `offset` (seconds into the
  clip it starts at, so two alike aren't in step), `flag` (it moves only while that story flag is
  set: a lift a lever starts; `flag_inverted`) and `paused`:
  `{"Mover1": {"speed": 0.5, "reverse": true}, "Lift*": {"flag": "lift_lever"}}`. They go as set in
  2D and 3D alike; from game code, `set_part("Mover1", {"paused": true})` and `part_settings()`.
  `speeds` is the short way to give only speeds (`{"Saw1": 2.0}`). `speed` plays them all faster or slower, and
  `place_of(node, seconds)` tells where one will be. Give the clip only these parts and the scenery
  another. Place it with `mds_node_add`.
- **Hazards:** MDS's `MDSHazard`s are 3D (`MDS25DHazards`, an `MDS25DObject` of kind `hazard`) and
  show their state: steel spikes or briar thorns sink into the floor while off, rattle half out as
  they warn and shoot up when on; a pit is a dark hole; a saw blade spins, running along its rail
  when it travels; a laser glows between two emitters, flickering as it warns; a fire jet burns
  with flames, a pilot light and firelight; a crusher is a spiked block on its rod; an electric
  fence crackles between two posts. The hazard itself does the rest, in 2D too: `control` turns it
  on and off on a timer (`on_time`, `off_time`, `time_offset`, warning `warn_time` first), with a
  story flag (`flag`, an `MDSSwitch`'s) or from game code (`turn_on()`, `turn_off()`,
  `toggle()`), `travel` moves it there and back (`travel_style` CRUSH slams it), and it makes
  sound where it is: built-in sounds for each look (`MDSHazardSounds`) or your own (`sound_on`,
  `sound_loop`, `sound_warn`, `sound_off`, `sound_hit`). A hazard under an `MDS25DClipBodies` is
  drawn by the room's own 3D scene instead. Place one with `mds25d_add_hazard`.
- **Animated 3D backgrounds:** behind every room (`background_3d`, `MDS25DBackground`) the room's
  own animated background (its `background`, as MDS draws it in 2D) hangs as a far sky
  (`background_sky`, `background_depth`), silhouette layers stand in the haze between it and the
  room (hills, mountains, tree lines, kelp, rock spires, crystals, pines, mushrooms, ruins), swaying
  or glowing, light shafts slant down and particles drift: leaves, bubbles, embers, snow, rain with
  lightning, spores, sparkles or dust. `background_preset` picks them (`auto`: from the room's 2D
  background, deep water gets kelp and bubbles, a forest canopy trees and leaves; a room without a
  2D background keeps its plain back wall), and a room, its
  area or the world can pick their own with the value `background_3d` (`none`, `hills`, `forest`,
  `water`, `embers`, `crystals`, `snow`, `storm`, `spores`, `ruins`, `sky`; `mds25d_background`
  sets it). A room with a background has no plain back wall (`background_replaces_wall`).
  `animation_speed` and `animations_paused` hold them with the rooms' animations;
  `MDS25DView.background()` gives a room's.
- **Room changes:** a change of room doesn't stop the game. The game loads the rooms the current
  room's gates lead to in the background as soon as it is entered (`MDSWorldGame.preload_gate_rooms`),
  and the view readies their 3D unseen (`preload_rooms`): a room's own 3D scene is loaded on a
  background thread and put in the 3D world hidden, so its shaders and textures are ready before the
  player gets there, and the room shows at once. The view builds a room's 3D as soon as it is in
  place (`MDSWorldGame.room_placed`), before the camera moves over and the screen fades back in.
  `transition_time` (0.2 s, out and in together; 0 leaves the game's own) makes the change quicker.
  Enemies' built-in 3D bodies (`MDS25DCreature`) are made once and copied: enemies alike share
  their meshes and materials, and the bodies of the next rooms' enemies are made ahead, one room a
  frame after the change, so going through a door needs no new shaders. (Before, every crossing
  built them again, which made new shaders compile and held the screen black a moment.)
- **Room kit:** set `MDS25DRoomStyle.kit` to an `MDS25DRoomKit` and the rooms built from
  collision look built from stone instead of plain blocks: the ground gets sandstone edges around
  carved cave rock (`cave_inside`, `border_width`), the one-way platforms become deep stone slabs
  (`deep_platforms`, `platform_depth`, `platform_height`) held up by pillars at their edges, with
  room to walk inside, under and above them (`supports`, `pillars_above`, `inner_walls`,
  `walk_room`), ledges run along each floor's front edge, an arcade of arches stands behind the play
  plane and broken ruins fade into the haze far behind it. `MDS25DRoomKit.preset()` gives three
  looks: `sandstone`, `castle` and `temple`. Every piece is built in, with a built-in stone and rock
  texture, or your own 3D scene or texture (`ledge_scene`, `support_scene`, `arch_scene`,
  `ruin_scenes`, `stone_texture`, `rock_texture`). Nothing in the kit collides: the 2D room still
  does the physics.
- **A kit's rules:** a kit dresses a room in steps, each an `MDS25DRule`: borders, ledges, supports,
  arcade and ruins. A kit whose `rules` list is empty, as every kit made before is, runs those five
  from its own settings. Give it a list to leave steps out, change their order or add your own; the
  built-in ones still read the kit's settings, and each rule has an `enabled` box. A step of your
  own is a script that extends `MDS25DRule` and adds its pieces in `apply()`:

  ```gdscript
  @tool # so the 2.5D dock runs it too
  class_name LanternRule
  extends MDS25DRule

  @export var lantern: PackedScene

  func apply(ctx: MDS25DBuildContext) -> void:
  	for edge: Dictionary in ctx.top_edges():
  		var piece := lantern.instantiate() as Node3D
  		piece.position = ctx.mapping.to_world((edge.a + edge.b) * 0.5, -0.5)
  		ctx.root.add_child(piece)
  ```

  The `MDS25DBuildContext` a rule gets knows the room: `top_edges()`, `wall_edges()` and
  `ceiling_edges()` (each found once for all rules), `open_parts()` of an edge other ground lies
  against, `bounds`, `style`, `mapping`, `cuts` and the kit's materials. Rules can work together: one
  leaves what it built with `publish()` and a later one reads it with `result()` (the supports
  publish `pillars`), and `reserve()` keeps a place that later rules check with `is_free()` (the
  supports reserve their pillars). The built-in rules don't check: they build what they always have.

  **Scattering pieces:** `MDS25DScatterRule` strews rocks, grass, crystals, trees or your own scenes over
  a room's floors, walls or ceilings, or behind it (`surface`). No kit has it by itself. Start a kit's
  `rules` with the built-in ones and add one after them for each surface or kind of thing:

  ```gdscript
  kit.rules = MDS25DRoomKit.built_in_rules()
  var rocks := MDS25DScatterRule.new()
  var rock := MDS25DScatterPiece.new()
  rock.prop = "rock" # or rock.scene = preload("res://...")
  rock.size = 0.6
  rocks.pieces = [rock]
  rocks.density = 8.0 # per 1000 px
  kit.rules.append(rocks)
  ```

  The kit's `scatter_amount` turns all its scatter rules up or down together (1: as they are).
  Each `MDS25DScatterPiece` has a `weight`, how often it is picked next to the others. The rule sets how
  many there are (`density`), how far apart (`spacing`) and from the ends of the floor
  (`edge_distance`), how deep (`depth_near`, `depth_far`), and their size, turn and lean at random
  (`scale_min`, `scale_max`, `turn`, `lean`). They stay behind where the player walks unless
  `in_front` is on, keep off doors, benches, hazards and pickups (`keep_clear`) and the kit's pillars,
  and never poke into other ground. They always pick on their own, so adding a rule moves nothing
  else; give a second one on the same surface another `seed_offset`. Pieces made only of meshes are
  drawn many at once (`MultiMesh`, one for each `chunk_size` square); those with scripts, animations or
  lights are nodes of their own, so keep them few. Built-in props come in `variants`, each drawn on
  its own. In a rule of your own, `ctx.objects()` lists the places of doors and the like,
  `ctx.in_ground()` says whether a shape would poke into the ground, and `result(&"scatter")` has what
  was strewn.

  **A seed for each rule:** by default the steps share one row of random picks, so taking the ledges
  away also moves the ruins. Turn on the kit's `separate_seeds` and each rule picks on its own, from
  the kit's `seed`, what kind of rule it is and its `seed_offset`: changing or reordering the others
  leaves it as it was. Give one rule another `seed_offset` to shuffle only that one. Turning it on
  moves the ruins and ledge blocks once; a kit saved without it looks as it did. A rule of your own
  draws from `ctx.rng`.

  **A kit for each area:** save a room style with its kit as a `.tres` and name it with the value
  `room_style_3d` on a room, an area or the world (`"room_style_3d": "res://areas/fen_style.tres"`,
  or the `mds25d_place_style` MCP tool). A room's wins over its area's, that over the world's, and
  that over the view's `room_style`. It goes for the room's water too. The 2.5D dock shows the room in
  it, and names it under the picture. A file that isn't a room style gives a warning, and the next one
  in that order is used. In code: `world.set_area_value("Fen", "room_style_3d", path)`, then
  `MDS25DView.rebuild_rooms()`; `room_style_of(id)` says which one a room has.

  `MDS25DRoomKit.built_in_rules()` gives the five, to start a list from in code. A script that
  extends `MDS25DRoomKit` and overrides `dress()` works as before.
- **Large rooms:** the ground is merged into chunks (`MDS25DRoomStyle.chunk_size`, 2048 px), each
  one mesh, so Godot can skip the chunks off screen; `draw_distance` (on the view or the style, m)
  stops drawing what is further from the camera than that.
- **Depth paths:** an `MDS25DPath` in a room bends its play plane in 3D: each bend (x px, angle,
  radius) turns the corridor into the screen or out of it. The ground, characters, props, lights
  and camera follow the bend; the 2D game still plays left to right.
- **Characters:** the player, enemies and bosses get an `MDS25DModel`: your own 3D model (a `.glb`
  or scene, scaled to the body, its animations played by state name) or a built-in figure. The
  player's figure poses for each MDS player state; enemies get a creature that fits their look
  (crawler, bat, turret, beetle, worm, knight; `MDS25DCreature`) and bosses a large knight with a
  sword. `MDS25DView.enemy_models` gives enemies your own models, by class name, group, script or node name.
- **A model's own animations:** the animations embedded in a model's `.fbx`, `.glb`, `.gltf` or
  `.blend` are listed in the inspector under **Animation map**, one dropdown per movement state
  (Idle, Run, Jump, Fall, WallSlide, Dash... every state of the player's, or an enemy's), so a model
  whose animations are named `Sprint` or `Rig|Breathing` is mapped without typing names. The picks
  go into `MDS25DModel.animations`; `(by name)` leaves a state to be found by name. Movement states
  loop even when the file's animation doesn't (`loop_moves`). Under an enemy or a boss the map lists
  its own states, read in the editor before the game builds them (`MDSEnemy.state_names()`:
  Waiting and Fight for an `MDSMoveEnemy`, Dormant, Idle and Stagger for an `MDSMoveBoss`, Hurt and
  Dead), and under **Fight moves** the animation name each of its fight moves asks for (the move's
  `animation`, else its kind: `strike`, `dash`...; `MDSEnemy.fight_animation_names()`), so each move
  gets its own animation and fps box.
- **Animation frames per second:** `MDS25DModel.animation_fps` shows the animation in whole frames:
  0 moves it smoothly every frame drawn, 8 to 12 holds each pose for a moment as hand-drawn
  animation does. `animation_speed` plays it faster or slower (1: as made); attacks and fight moves
  stay timed to their blow either way. The built-in figure follows both. A state can have its own
  frames a second, set under its animation in the **Animation map** (`Run fps`, `Idle fps`,
  `Attack fps` for every attack; `animation_fps_by_state`); one left at 0 uses `animation_fps`.
- **Attacks:** an attack's swing is timed to the 2D attack's frames: the model's attack animation is
  sped up or slowed so its `hit` marker lands as the hitbox comes out (`MDS25DAttackTiming`). The
  MCP tool `mds25d_match_attack` does the reverse, setting the attack's frames from the animation.
- **Fight moves:** an enemy or boss fighting with moves (the Fight editor's) plays each move's own
  animation on its model: the move's `animation`, else its kind (`strike`, `dash`, `beam`,
  `shoot`...), mapped in `MDS25DModel.animations` or found by name. It is sped up or slowed so its
  `hit` marker lands with the move's blow (its windup or telegraph), or stretched over the move
  without one; a move the model has no animation for keeps the state's. A knight or boss creature
  swings in time with it. MDS only tells (`MDSEnemy.move_started`, `move_ended`), so a 2D game
  loads no 3D code.
- **Attachments:** `MDS25DModel.attachments` hangs weapons, shields, lanterns, hats or orbs
  (`MDS25DAttachment`: a built-in shape or your scene) on a hand, the head, torso, hips or a foot,
  shown always or only in some states.
- **Objects:** pickups, benches, checkpoints, map boards, switches, doors, arena bars, barriers,
  breakable walls, NPCs and lore tablets get a 3D look (`MDS25DObject`, `auto_objects`) that
  follows the 2D object and shows its state: a door slides open, a switch is thrown, a checkpoint
  lights up. `object_models` (kind -> scene) or an `MDS25DObject` you add yourself sets your own.
  Its `part` names a part of the room's own 3D scene to be the object (it moves with a platform,
  stretches with rising ground), and kind `none` gives it no look.
- **Platforms:** one that stays is part of the room's stone. One that moves, crumbles or comes and goes
  (`MDSMovingPlatform`, `MDSCrumblingPlatform`, `MDSTimedPlatform`) is an object of its own (kind
  `platform`), in the platform's `color`: it travels, shakes and vanishes as the 2D one does.
- **Acrobatics:** swing bars and ropes (`MDSSwingPoint`) are 3D poles and ropes, and a held rope
  sways with the player, who tilts with the swing around their hands. Run walls (`MDSRunWall`) are
  worn stone panels on the back wall. Rising ground (`MDSRisingGround`) is a block of its colour that
  rises and sinks with it. The returning blade (`MDSReturningWeapon`) is a spinning
  three-bladed disc, and the time shadow (`MDSPlayerShadow`) a see-through figure in the pose the
  player had. The built-in figure has poses for wall running and swinging.
- **Currents, rafts and planes:** an `MDSCurrent` is running water (kind `current`, `MDS25DWater.stream()`), which
  starts and stops with it. A rising ground with a `thickness` is a raft, moving up and down whole; a kind `current`
  object under it is the column of water that carries it. In a room with planes (`MDSPlane`) the player and the
  enemies stand their plane's `depth` metres from the play plane and walk there in `MDS25DModel.plane_time` seconds.
  An `MDS25DObject` under a plane whose `part` names pieces of the room's 3D scene makes them see-through
  (`away_alpha`) while the player is behind them, and so is an enemy in front of the player (`MDS25DModel.away_alpha`).
- **Columns that fall, slabs that tip:** an `MDSToppling` or `MDSSeesaw` with an `MDS25DObject` (kind `none`, `part`) under it
  turns that part of the room's 3D scene. The column is made standing, its origin at the front of its foot; the slab level,
  its origin at its pivot.
- **Wheels, basins, waves and swinging gates:** an `MDS25DObject` (kind `none`, `part`) under an `MDSTippingBasin`, `MDSWave` or
  `MDSSwingGate`, or under what an `MDSWheel` turns, moves that part of the room's 3D scene. Origins: a wheel's and a basin's at the
  axle, a gate's at the foot of its post (made shut in the plane it starts in), a wave's on the floor under it, running right.
- **Turning arms, boards, glass bells and rollers:** the same under an `MDSTurntable`'s children, an `MDSSpringboard`,
  `MDSBellJar` or `MDSRoller`. Origins: an arm's at the axle, a board's at the middle of its top, a glass bell's at the middle
  of its rim, a roller's at its centre. An `MDSGeyser` is seen as water by itself (kind `current`), as high as it is.
- **Platforms on a wheel that a flag turns:** `MDS25DClipBodies.follow` takes its clip's time from the room's own animations.
- **Things that swing through the depth:** an `MDSPendulum` with `swing` DEPTH swings what hangs from it out toward
  the camera and back in. An `MDS25DObject` (kind `none`, `part` the bell in the room's 3D scene) under what hangs
  from it draws it out there, leaning; its `floor_shadow` grows as it comes, and it is see-through
  (`covering_alpha`) while it hangs between the camera and the player. Who rides on a platform of it goes out with
  it, and comes back to the play plane in `MDS25DModel.leave_time` seconds after jumping off. Where the play plane
  is bent (`ring`) it swings straight out from the bend.
- **Areas that go round a tower:** an area with `ring` closes on itself (`MDSWorld.get_area_ring()`): its rooms
  stand on the outside of a circle whose middle is behind the play plane, `width / ppm / 2 pi` metres away, and
  walking on past the last room comes round to the first with no cut. Its rooms' own 3D scenes are modelled bent to
  that circle, each from its left edge; whatever moves in them (`MDS25DObject.part`) goes along the bend. Behind all
  of them stands the area's `backdrop_3d` (`{"scene": "res://....glb", "at": [x, y], "depth": 0}`), as the far side of
  the hollow, and `look_3d` is the area's own light (`MDS25DLook`: `sun_color`, `sun_energy`, `sun_down`, `sun_side`,
  `sky`, `ambient`, `ambient_energy`, `fog`, `fog_density`, `exposure`, `glow`, and `time`, the seconds it takes to come).
  A room's own `look_3d` goes over it. Set them with `mds25d_area`. Where an atmosphere shows (`MDS25DAtmosphere`,
  below) it lights the place by itself and looks are not used; its sun turns with a ring all the same.
- **Props:** an `MDS25DProp` in a room puts 3D scenery in front of or behind the play plane: a
  built-in kind (tree, pine, bush, rock, pillar, crystal, mushroom, crate, grass, lantern,
  stalagmite, arch, gear, cog, water wheel) or your scene, one or scattered along a stretch. Props
  never collide. Each one turns about its up axis (`turn`) and leans about its foot, toward the
  camera or away (`lean`) and to the right or left (`lean_side`), as the camera sees it; scattered
  copies can each lean their own way (`scatter_lean`), for fallen columns or a crooked row of posts.
- **Machinery:** the gear (a spoked wooden wheel with teeth and a brass ring), the cog (a solid iron
  wheel) and the water wheel (paddles between two rims) turn about their hub on an axle into the
  wall. Set `MDS25DProp.spin` (degrees a second; + anticlockwise as the camera sees it). A scene of
  your own turns its part named `Spin`, or the whole scene about its origin.
- **Water:** MDS's 2D water stands in 3D (`water_3d`, `MDS25DWater`). An `MDSWater` becomes a pool
  whose top edge is the surface, reaching from behind the play plane to in front of it
  (`water_depth_back`, `water_depth_front`; the room style's depths when left at -1): its surface
  waves and shines, the body darkens with depth and shows the stone through it, bent, light ripples
  across it and foam rings the surface where it meets stone, all in the 2D water's colours. An
  `MDSWaterfall` becomes a falling sheet with its lip curling back into the wall, streaks pouring
  at its `flow_speed`, white water where it lands and mist rising; an `MDSHotWaterfall` glows and
  steams. A fall stands `waterfall_depth` m from the play plane (-0.4), further back or in front of
  the player when its `depth` is BACKGROUND or FOREGROUND, or exactly where the metadata
  `mds25d_depth` says. The 2D node keeps working (swimming, drag, a fall's push); only its drawing
  hides while the 3D shows.
- **Lights:** every `MDSLight` gets a 3D light with shadows (`lights_3d`, `MDS25DLights`), with its
  colour, radius, flicker and pulse, a little in front of the plane (`light_depth`).
- **Effects:** hit sparks (`MDSHitParticles`) burst in 3D, and the player kicks up dust when landing,
  jumping and running. A body hit by ice or shock wears the frost or the arcs on its model, not in a
  flat square around it (`effects_3d`, `MDS25DEffects`). With `soft_zones` on, the places a boss's
  attack warns of glow with no hard edge, gather and burst, in the attack's own colours.
- **Art style:** an `MDS25DArtStyle` on the view gives everything toon shading (`bands`, `shade`,
  `rim`) and an ink outline (`outline_color`, `outline_width`; `outline_rooms` for the ground too).
- **MDS-SRP:** with a Look running, the 3D is drawn inside the pipeline's world layer, so grade,
  fog and light shafts apply to it. `MDS25DGlow.mark()` (or `MDS25DModel.glow`) makes 3D glow with
  MDS-SRP's bloom.

## Menu themes

Five themes for a game's menus, health bar, dialogue and other screens come with this add-on, drawn with depth to suit a 2.5D game:
Palace of Sand, Paper Theatre, Brassworks, Crystal Deep and Neon District. Pick one, or copy one to design your
own, in the World panel: **Scenes > Menu themes (menus, health bar, dialogue)...**. Players see only the one you pick. The
MDS README tells more under "Menu themes: the whole game's look".

## Painted places

What an open-air game needs around the rooms: a sky and light of its own for each area, wind that can
be told to blow, creatures that are freed instead of killed, runs ahead of a storm. All of it is data
in the world and nodes in the rooms, with no code.

- **Atmospheres:** an `MDS25DAtmosphere` is the light and air of a place: its painted sky, clouds and
  stars, the sun, the soft light from the sky, haze, colours, a light that stays by the player, light
  shafts, gusts and what drifts in the air (seeds, petals, leaves, dust, mist, embers, spores, snow, rain, sparks). Name one
  with the value `atmosphere_25d` on a room, an area or the world, or a list whose first met condition
  counts, so a valley brightens for good once its wind is back:
  `[{"when": "fen_awake", "use": "res://areas/fen_awake.tres"}, {"use": "res://areas/fen.tres"}]`.
  The view blends from one to the next as the player walks over (`MDS25DView.atmosphere_time`), or give
  the whole game one (`MDS25DView.atmosphere`). `backdrop` is a 3D scene far behind (hills, a skyline,
  a sleeping giant) that moves slower than the rooms (`backdrop_follow`, `MDS25DDistance`).
- **Wind:** the value `wind_25d` says how much it blows, from 0 to 1, always (`0.4`) or once a
  condition is met: `{"flag": "bell_rung", "still": 0.0, "strength": 1.0, "rise_time": 2.5, "delay": 0.9}`.
  Every shader gets it as the global `mds25d_wind`, and where the player is as `mds25d_player`:
  painted grass sways and parts round them, clouds move, lines of wind show.
- **Painted shaders** (`addons/MDS25D/shaders/painted/`): ground, foliage, character, far hills, sky,
  light shafts, glass and gale. They draw in soft strokes from vertex colours, so a model from Blender
  needs no textures.
- **Importing many copies:** with Project Settings > `mds25d/import/materials_folder` set, a material
  of a `.glb` named as one of that folder's `.tres` files is replaced by it, so one file changes every
  room. Copies that share a mesh in Blender (Alt+D) become one MultiMesh (`mds25d/instance_repeats`,
  `mds25d/repeats_chunk`), and a part whose name holds `noshadow` casts no shadow. Each scene has the
  options in its Import dock (`MDS25DSceneImport`).
- **Hushed creatures:** an `MDS25DHushed` with an enemy under it holds it in a glass shell, grey. Each
  hit cracks the shell; the last one bursts it and the creature is free: it runs or flies off, or stays
  and lives in the room (`after`). It sets `flag` and counts into `counter`, so an ending can ask for
  `flag:freed>=20`. Bosses work the same.
- **Wind runs:** an `MDS25DWindRun` is a run ahead of a wall of wind, water or sand along its `points`.
  It begins once `starts_when` is met (`boss:Old Pike`) and the player is at the start. Caught, they are
  hurt and put back; at the end `flag` is set and it never comes again.
- **Walls that a dash breaks:** `MDS25DDashWall`, an `MDSBreakable` that only the states in `moves`
  break. The dash goes on through it.
- **Deep water:** `MDS25DDeepWater` over an `MDSWater` puts back a player who can't swim yet and does
  nothing once `safe_with` is met. Water that goes on into the next room stays water with it.
- **Jumps that forgive:** two states to add under the player's StateMachine. `MDS25DAirJumpState`
  (named AirJump) lets the double jump come while the player still rises and shows the model's AirJump
  clip; `MDS25DWallKickState` (WallKick) lets a wall jump come up to `grace` seconds after the wall.
- **Safe ground:** an `MDS25DSafeGround` under the player keeps the spot that hazards send it back to
  away from edges, so nobody is put back on a ledge only to slip off again, nor into the air of a shaft
  they fell through.
- **Arenas with open sky:** an `MDS25DArenaKeep` under an `MDSBossArena` stands an unseen wall over its
  closed doors, so nobody glides out of the fight, and opens them for a player who is outside all the same.
- **Health in the game's own shape:** `MDS25DHud`, an `MDSHud` whose marks are seeds, leaves, drops,
  flames or your own pictures. With `health_look` on **Bar** it is one flowing bar, as `MDSHud`'s.
- **Titles and credits:** an `MDS25DTitle` beside an `MDSTitleScreen` opens the title as the game
  starts, with the live 3D world behind it: the camera rests on `look_at`, the `logo` stands over it and
  the nodes in `hide` wait. When `credits_when` holds (`flag:the_end`) it rolls `credits` over the world
  and shows the title again. Its Options button opens the kit's options.
- **Objects with clips:** when the scene of an `MDS25DObject` has an AnimationPlayer, its own clips show
  the object's state: `Idle`, `Open`, `Shut`, `Ring` (or `On`) and `Talk`. An NPC turns to whoever
  speaks to it and otherwise a little to the camera (`toward_camera`), and `scene_scale` sets its size.
- **Models:** `MDS25DModel.toward_camera` turns a character a little to the camera, `hurt_flash` lights
  it up when it is hit, and an attachment's `needs_ability` shows a weapon only once it is found.

## In the editor

Enabling the add-on adds a **2.5D** dock (`MDS25DPreview`): the room open in the 2D editor as the
game will draw it, rebuilt as you edit, with its props, objects and lights. Pick perspective or
orthographic, the tilt and the angle; **Follow 2D view** keeps the 3D camera on the 2D editor's
view, and **Toon** tries the art style. When the room has its own 3D scene (the room value
`scene_3d`), the dock shows that scene, with the room's 2D collision drawn over it on the play plane
(solid ground in cyan, one-way platforms in yellow) so you can line the model up with where the
player walks. **Room's 3D scene** switches back to the ground built from collision, and
**Collision** hides the outline. A room built from its collision shows in the style and kit its
place names (`room_style_3d`); one set only on the game's `MDS25DView` isn't known here, so such a
room shows as plain blocks. **Make collision** makes the room's collision from its 3D scene
(see Collision from the 3D scene above; Ctrl+Z takes it back). A missing file, or a scene that isn't 3D, falls back to the built
ground with a note. `MDS25DPath`, `MDS25DProp` and `MDS25DObject` have their own
icons, and paths and props draw where they are in the 2D editor.

## MCP tools

With the add-on enabled, the MDS MCP server gains a tool for each part of MDS 2.5D (to run the server without
the editor, `godot --headless --path . --script res://addons/MDS25D/mcp/mds25d_mcp_main.gd` has them too):

- `mds25d_settings`: the world's view (on, projection, tilt, angle, ppm).
- `mds25d_view`: the `MDS25DView` in the game scene (added if it has none): hiding the 2D ground and
  backgrounds, `auto_models`, `enemy_models`, `object_models`, `auto_objects`, `effects_3d`, `draw_distance`,
  the rooms' animations (`room_animations`, `animation_speed`, `animations_paused`), the 3D
  backgrounds (`background_3d`, `background_preset`, `background_sky`, `background_depth`,
  `background_replaces_wall`), room changes (`preload_rooms`, `transition_time`),
  and the water (`water_3d`, `water_depth_back`, `water_depth_front`, `waterfall_depth`). Water
  itself is placed with MDS's `mds_room_place` (effect `water`, `waterfall`, `hot_waterfall`).
- `mds25d_light`: the sun, 3D lights from MDS lights, and the Environment.
- `mds25d_art_style`: toon, standard or off, and each of its values; `use` and `save_as` share a `.tres`.
- `mds25d_room_style`: how rooms are built from collision; `reset`, `use` and `save_as`.
- `mds25d_biome`: a starter biome for a room, an area or the world, with the dock's controls (`density`,
  `ruins`, `haze`, `main_color`, `shuffle`, `seed`, `play_3d`); for a room it replies with what to know about it.
- `mds25d_room_pieces`: the pieces a room's biome or kit makes, and changes to single ones (`move`, `move_depth`, `turn`,
  `lean`, `scale`, `hidden`, `locked`, `swap`, `reset`); it lists the changes that found no piece, too.
- `mds25d_room_bake`: bakes a room (`bake: true`), unbakes it (`false`), or tells whether its bake is out of date.
- `mds25d_room_kit`: the room kit on the room style: a preset (`sandstone`, `castle`, `temple`, or
  `off`), each of its colors, sizes and switches, and your own 3D scenes or textures for its pieces
  (`""` for the built-in one); `rules` sets its steps (`[{"rule": "arcade"}, {"rule":
  "res://lantern_rule.tres"}]`; `[]`: the built-in ones; `{"rule": "scatter", "surface": "floor", "pieces": [{"prop": "rock"}],
  "density": 8}` strews pieces); `separate_seeds` gives each its own
  random picks; `use` and `save_as` share a `.tres`.
- `mds25d_room_scene`: a room's own 3D scene (`scene_3d`; `""` builds it from collision again).
- `mds25d_room_collision`: a room's 2D collision made from its own 3D scene (`source`: auto,
  collision or meshes; `depth`: where the play plane is cut).
- `mds25d_area`: an area as a ring (`ring`), the 3D scene behind its rooms (`backdrop`) and its own light
  (`look`), or a room's `look`.
- `mds25d_place_style`: makes a room style (`path`, `set`, `kit`: a preset or a kit `.tres`) and gives
  it to a room, an area or the world (`use`).
- `mds25d_background`: the animated 3D background preset of a room, an area or the world
  (`auto`, `none`, or a preset), and what a room shows.
- `mds25d_add_hazard`: a hazard in a room: its look, size, control (always, timed, flag, manual)
  and timing, travel, and sound.
- `mds25d_room_animations`: how the clips in a room's own 3D scene play (`play`, `speed`, and per
  clip `play`, `loop`, `speed`, `flag`, and its `sound`, `hit_sound`, `hit_times`,
  `sound_volume_db`, `sound_range`, `sound_at`, `sound_follows_speed`; `null` puts a clip back as
  it was, `reset` clears them);
  with nothing set it lists the clips, their lengths and what each does.
- `mds25d_model`: an `MDS25DModel` on the player, an enemy, a boss or any 2D body, with its
  animations, `animation_fps`, `animation_fps_by_state`, `animation_speed`, `loop_moves`, size, depth, figure colors and glow,
  and attachments. It checks the model, lists its own animations (`model_animations`) and says
  which animation each state plays.
- `mds25d_object`: an `MDS25DObject` on a gameplay object: a built-in kind or a 3D scene.
- `mds25d_add_prop` (with `spin` for machines, and `animations`, `animation_speed` for a scene's clips), `mds25d_add_path` (bends: [] removes it), `mds25d_check_model` (the check below)
  and `mds25d_match_attack`.
- `mds25d_get`: reads all of it for a world, its game scene and a room.

## Importing models

`MDS25DModelCheck.check("res://models/knight.glb")` (or the MCP tool `mds25d_check_model`) says
what to fix in a model. To pass:

- **A 3D scene with meshes:** a `.glb` or `.gltf` (best), `.blend`, `.fbx` or `.tscn`, imported as a
  scene (Godot's default for glTF).
- **Feet at the origin**, standing on y = 0. The model is scaled to the body's height, so any size
  works, but a model far off its origin is placed wrong.
- **Facing:** the front along +z (glTF's front). A model that faces left in its own scene sets
  `model_faces_right` off.
- **Animations named for the states:** idle, run, jump, fall, attack, hurt, death, wallslide, dash,
  in any case, or starting or ending with it (`run_loop`, `Armature|Idle`; the object name an
  export puts before `|` is left out); the inspector's **Animation map** (or
  `MDS25DModel.animations`) maps other names. The game finds them as the model check does. A state with no animation keeps
  the last one playing. A boss's fight moves are found the same way by their kind (`strike`, `dash`,
  `beam`...) or the move's `animation`.
- **Hit markers:** in each attack animation, a marker `hit` (or `hit_start`) where the blow lands and
  `hit_end` where it stops (Animation panel: right-click the time line > Insert Marker).
- **Bones for attachments:** a skeleton with bones named like `hand_r`, `hand.r`, `RightHand` or
  Mixamo's `mixamorig:RightHand` (also head, spine/chest, hips, feet).
- **Not too heavy:** under about 60,000 triangles; characters are small on screen.
