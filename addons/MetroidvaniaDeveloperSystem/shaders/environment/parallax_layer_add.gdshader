shader_type canvas_item;
render_mode blend_add;
// One layer of a parallax background (MDSParallaxBackground) whose light is added to what is
// behind it (MDSParallaxLayer.blend_add): glows, light shafts, fog that brightens. The body is
// in parallax_layer.gdshaderinc.

#include "res://addons/MetroidvaniaDeveloperSystem/shaders/environment/parallax_layer.gdshaderinc"
