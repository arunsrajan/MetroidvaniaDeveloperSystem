@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSLightShape
extends Polygon2D
## Light of any shape for MDS-SRP's 2D lighting: a beam through a window, light pooling under a
## lamp, a glowing crack. Draw its polygon (or give it a texture: a soft gradient works well); its
## color and alpha are the light added. In the game it is drawn on the Light render layer (bit
## 7) only, so it lights the world without being seen. Needs a Look with an [MDSLightPass].

## Brightness: multiplies its color.
@export_range(0.0, 8.0, 0.01) var energy := 1.0:
	set(v):
		energy = v
		_apply()

func _ready() -> void:
	_apply()
	if not Engine.is_editor_hint():
		MDSRenderLayers.mark_light(self)

func _apply() -> void:
	self_modulate = Color(energy, energy, energy, 1.0)
