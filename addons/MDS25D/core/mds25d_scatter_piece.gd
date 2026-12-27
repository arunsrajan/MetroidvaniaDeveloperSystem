@tool
class_name MDS25DScatterPiece
extends Resource
## One kind of thing an [MDS25DScatterRule] scatters: a built-in prop or a 3D scene of your own. Its
## origin goes on the ground, its y axis away from it.

## A built-in prop ([constant MDS25DShapes.PROPS]). Not used with [member scene].
@export_enum("tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch", "gear", "cog", "water_wheel") var prop := "rock"
## Your own 3D scene. One made only of meshes is drawn many at once; one with scripts, animations,
## lights or the like is put in as it is, a node for each.
@export var scene: PackedScene
## How tall it is (m). 0: as made, 1 m for a built-in prop.
@export_range(0.0, 50.0, 0.01) var size := 0.0
## The built-in prop's color. Transparent: its own.
@export var color := Color(0, 0, 0, 0)
## How often it is picked, next to the rule's other pieces (0: never).
@export_range(0.0, 100.0, 0.01) var weight := 1.0
## How many shapes a built-in prop comes in. Each is drawn on its own, so fewer draw faster.
@export_range(1, 8) var variants := 3
