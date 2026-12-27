@tool
class_name MDS25DBuildContext
extends RefCounted
## The room a kit is dressing, as its rules see it ([method MDS25DRule.apply]).
## [method MDS25DRoomKit.dress] makes one for each room.

## The kit whose rules run.
var kit: MDS25DRoomKit
## Where the pieces go.
var root: Node3D
## What collides in the room (px): [method MDS25DRoomBuilder.collect]'s list.
var solids: Array = []
## The room (px).
var bounds := Rect2()
var style: MDS25DRoomStyle
## Where the 2D world is drawn in 3D.
var mapping: MDS25DMapping
## Where pieces are cut to follow a bending path (2D x, px, sorted; empty: nowhere), for
## [method MDS25DRoomBuilder.add_prism].
var cuts := PackedFloat64Array()
## The random generator the rules share, from the kit's seed.
var rng: RandomNumberGenerator
## The kit's stone.
var stone_material: StandardMaterial3D
## The kit's stone for what stands far behind: it takes no shadows.
var far_material: StandardMaterial3D
## The kit's stone for what stands under the platforms: it takes no shadows.
var lit_material: StandardMaterial3D
## The kit's cave rock. It takes no shadows.
var rock_material: StandardMaterial3D
## How many pieces of each kind were built ({name: number}), kept on the room's "Kit" node as the
## metadata [code]mds25d_kit[/code].
var counts := {}

## Adds [param n] pieces of kind [param kind] to [member counts].
func add_count(kind: StringName, n: int) -> void:
	counts[String(kind)] = int(counts.get(String(kind), 0)) + n
