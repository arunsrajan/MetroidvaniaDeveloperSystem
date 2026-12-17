# MDS 2.5D

A second add-on beside the Metroidvania Developer System: the game still plays in 2D (MDS's
movement, combat, collision, rooms, gates, saving and map, all unchanged) and is drawn in 3D.

Needs the Metroidvania Developer System in `addons/MetroidvaniaDeveloperSystem/`.

## Try it

Run `examples/mds25d_demo/game.tscn`: the gameplay demo with an `MDS25DView` added.

## Use it in a game

- **One game scene:** add an `MDS25DView` node as a child of your `MDSWorldGame`.
- **Every game of a world:** enable the add-on (Project Settings > Plugins > MDS 2.5D) and set the
  world setting `view_25d` to `true`. The add-on's `MDS25D` autoload then gives the game a view.
  `view_25d_angle` (degrees) and `view_25d_ppm` (pixels to a metre) tune it.

## What the view does

- **Camera:** `MDS25DCamera` follows the 2D camera every frame (position, zoom and turn), so the 3D
  play plane is exactly where the 2D world is drawn. 64 px is 1 m by default; `view_angle` is the
  perspective (0: flat, orthogonal).
- **Rooms:** each room's 3D is built from what collides in it (`MDS25DRoomBuilder`): solid
  freeform shapes, platforms, tile layers and static bodies become blocks with lighter tops, with a
  wall behind (`MDS25DRoomStyle`). The 2D ground is faded out but still collides. A room can use a
  hand-made 3D scene instead: the room value `scene_3d` in the world file.
- **Characters:** the player and enemies get an `MDS25DModel`: your own 3D model (a `.glb` or scene,
  scaled to the body, its animations played by state name) or a built-in jointed figure that poses
  for each MDS player state. It stands on the body's feet and turns with `facing`.
- **MDS-SRP:** with a Look running, the 3D is drawn inside the pipeline's world layer, so grade,
  fog and light shafts apply to it. `MDS25DGlow.mark()` (or `MDS25DModel.glow`) makes 3D glow with
  MDS-SRP's bloom.

## Not yet

3D paths that turn in depth, 3D lighting from MDS lights, MCP tools and editor tools for the add-on.
