@tool
class_name MDS25DRoomStyle
extends Resource
## How [MDS25DRoomBuilder] turns a flat room into 3D: how deep the solid ground is, the wall behind
## the room and the colors used where the room's own art gives none.

## How far solid ground reaches behind the play plane (m).
@export_range(0.0, 30.0, 0.1) var depth_back := 3.0
## How far solid ground reaches in front of the play plane (m). A little in front, so characters
## stand on the floor and not on its front edge.
@export_range(0.0, 10.0, 0.05) var depth_front := 0.6
## How deep one-way platforms are, centred on the play plane (m).
@export_range(0.05, 10.0, 0.05) var platform_depth := 1.2
## How thick one-way platforms are drawn (px), from their top down.
@export_range(2.0, 128.0, 1.0) var platform_thickness := 16.0
## A kit of 3D pieces that dresses the rooms: stone ground, ledges, columns under platforms, an
## arcade of arches behind and ruins in the haze ([MDS25DRoomKit]). Empty: plain blocks.
@export var kit: MDS25DRoomKit
@export_group("Back wall")
## A wall behind the room, the size of the room, so the view never looks into empty space.
@export var back_wall := true
## How far behind the play plane the back wall stands (m).
@export_range(0.5, 60.0, 0.1) var back_wall_depth := 4.0
@export var back_wall_color := Color("#1b2230")
## How far the back wall reaches past the room on every side (px), so a camera looking in at an
## angle near the room's edges still sees wall.
@export_range(0.0, 4096.0, 1.0) var back_wall_margin := 640.0
@export_group("Colors")
## Faces of tile layers and bodies, where the art has no color of its own.
@export var plain_side := Color("#3a4456")
@export var plain_top := Color("#5d7a4a")
## How much lighter the faces on top of ground are than its sides.
@export_range(0.0, 1.0, 0.01) var top_lighten := 0.12
## Use the freeform styles' fill textures on the 3D faces (projected from the side, front and top).
@export var use_textures := true
## Metres a texture repeats over (with [member use_textures]).
@export_range(0.25, 32.0, 0.05) var texture_metres := 4.0
@export_range(0.0, 1.0, 0.01) var roughness := 0.9
@export_group("Large rooms")
## The ground is merged into one mesh per square this big (px), so the parts of a large room out of
## view are left out of drawing (0: one mesh per kind for the whole room).
@export_range(0.0, 16384.0, 1.0) var chunk_size := 2048.0
## Ground further than this from the camera is not drawn (m; 0: always drawn).
@export_range(0.0, 1000.0, 1.0) var draw_distance := 0.0
