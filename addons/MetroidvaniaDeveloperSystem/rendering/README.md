# MDS-SRP: the 2D render pipeline

A small, Unity-style scriptable render pipeline for 2D games built with MDS: glow (bloom), light
shafts (god rays), heat haze and water distortion, depth fog and film-like color grading, all
driven by a swappable **Look** (`MDSPipelineAsset`, like a URP asset) made of ordered **render
passes**. A world, an area or a room picks its Look, so walking from a luminous forest into a
volcanic cave changes the whole mood. GDScript and GLSL compute shaders; no engine changes.

Needs the **Forward+** or **Mobile** renderer. With Compatibility (or headless) the pipeline turns
itself off and the game draws as usual.

## For level designers, in 8 steps

1. **Pick a Look for the world**: MetDevSys panel > Scenes > World settings > Presentation > **Look**
   (the **+** menu lists the ready-made ones: `default`, `spirit_forest`, `ember_depths`,
   `moonlit_caves`, `sunken_ruins`, `haunted_crypt`, `crisp_pixels`, then your own Look files
   under **Your Looks**). Set **Render quality** if you want low-end machines covered.
2. **Give areas their own Look**: Areas tab > select an area > **Look**. A room can override it
   (Inspect tab > **Look**), or say `none` for no pipeline there.
3. **Play** (Play from here, or the game scene). `MDSWorldGame` adds an `MDSPipeline` and swaps
   the Look as the player arrives in each room.
4. **Make things glow**: select sprites, then Scenes > Rendering > **Selection: glowing**.
   Light-giving environment effects (light shafts, wisps, fireflies, embers, lava, lightning...)
   glow on their own. A modulate above 1 (3, 3, 3) makes a glow stronger.
5. **Light shafts**: Scenes > Rendering > **Add god-ray source**, and move it to the sun or a lamp.
6. **Heat haze, water, shockwaves**: Scenes > Rendering > **Add distortion mask**, set its Mode and
   size. A shockwave plays when you call `pulse()` (a boss slam, an explosion).
7. **Depth**: make your parallax layers `MDSDepthLayer`s (a Parallax2D) and set each one's
   **Depth** (far 0.7, middle 0.35, gameplay 0). The fog color follows the Look.
8. **A different Look in part of a room** (a glowing grotto in a dark cave): Scenes > Rendering >
   **Add Look zone**, size its shape, and pick its Look.

The Room view's **Layers** section has a render-layer filter: see what glows (Emissive) or what
bends the picture (Distortion).

## How it works

```
Game scene (one World2D)
 |-- everything on visibility layer 1 (World) ------> SubViewport "world"      (HDR)
 |-- glowing items, layer 2 (Emissive) -------------> SubViewport "emissive"   (HDR, transparent)
 |-- direction maps, layer 3 (Distortion) ----------> SubViewport "distortion" (LDR, transparent)
 |-- CanvasLayers (HUD, menus): layer 20 (UI) ------> the screen, drawn on top
Render thread, every frame:
 world --blit(+backdrop)--> A --distortion--> B --bloom--> A --god rays--> B --grade--> output
```

- **World is layer 1**, the layer every CanvasItem starts on, so an existing game draws through the
  pipeline unchanged. The pipeline puts everything inside a CanvasLayer on the UI layer (20) by
  itself, and the screen then draws only that, so HUDs stay sharp and the world isn't drawn twice.
- A viewport draws an item only if the item **and all its parents** share a layer with it: the
  pipeline (and the Rendering menu) give the parents of glowing and distortion items those layers.
  Their own drawing then glows too, so keep glowing things under plain Node2D containers.
- `MDSBackdropView`'s distance is a world of its own; with a pipeline running it is drawn under the
  world layer by the blit pass.
- One frame of latency (render-thread work queued in `_process`), not noticeable for post-processing.

| Unity SRP / URP | MDS-SRP |
|---|---|
| RenderPipelineAsset (URP Asset) | `MDSPipelineAsset` (a Look) |
| ScriptableRenderPass / RendererFeature | `MDSRenderPass` subclasses |
| CommandBuffer, RTHandles | RenderingDevice compute lists, textures in `MDSRenderContext` |
| Rendering Layer Mask | `CanvasItem.visibility_layer` + `SubViewport.canvas_cull_mask` (`MDSRenderLayers`) |
| Volume | Look per world / area / room, `MDSPipelineZone` |

## Files

| | |
|---|---|
| `core/mds_pipeline.gd` | `MDSPipeline`, the node that runs a Look |
| `core/mds_pipeline_asset.gd`, `core/mds_layer_def.gd` | the Look and its render layers |
| `core/mds_render_context.gd`, `core/mds_render_pass.gd` | what passes share; the pass base class |
| `core/mds_render_layers.gd` | the layer bits and helpers to put nodes on them |
| `core/mds_looks.gd` | the ready-made Looks (saved to `presets/` by `tools/srp/make_presets.gd`) |
| `core/mds_god_ray_source.gd`, `core/mds_distortion_mask.gd`, `core/mds_depth_layer.gd`, `core/mds_pipeline_zone.gd` | nodes for levels |
| `passes/` | blit, grade, bloom, distortion, god rays |
| `shaders/` | the compute shaders (`*.glsl`) and canvas shaders (`*.gdshader`) |
| `editor/mds_rendering_tools.gd` | the Rendering menu |

## Your own Looks

A Look is an `MDSPipelineAsset` saved as a `.tres`, in any folder of the project (not in the
plugin's `presets/`, which an update replaces). Duplicate a ready-made one from `presets/` in the
FileSystem dock, or Create New > Resource > MDSPipelineAsset, and change its passes in the
Inspector. The Look fields' **+** menu lists the project's Look files under **Your Looks**; you can
also drag one onto a field or type its path.

## Writing a pass

```gdscript
@tool
class_name MyChromaticPass
extends MDSRenderPass

@export var amount := 0.003

func _get_kernels() -> Dictionary:
	return {&"main": "res://my/chromatic.glsl"}

func execute(ctx: MDSRenderContext) -> void:
	dispatch(ctx, &"main", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, amount]), ctx.size)
```

Read `ctx.src`, write `ctx.dst` (a pass that does nothing must still `ctx.copy(ctx.src, ctx.dst)`).
Layer textures (`ctx.layers`) are only sampled. Make your own textures in `on_resize` with
`ctx.make_texture()` and free them with `ctx.trash()` (never `free_rid`: the screen may still show
them). Push constants are padded to 16 bytes for you; keep the shader's `Params` block in step with
the array. Add the pass to a Look before the grade pass, which stays last.

## Troubleshooting

| You see | Likely cause |
|---|---|
| Nothing changes | Compatibility renderer, or no Look on the room (check World settings, Areas, Inspect). |
| Screen black, HUD visible | The Look has no layer named `world`, or the level is not on layer 1 (check parents). |
| World drawn twice / ghosting | The Look's `ui_cull_mask` includes layer 1. |
| A HUD is hidden | It is on a CanvasLayer below the pipeline's `output_canvas_layer` (0). |
| Too dark or washed out | Toggle the grade pass's `convert_to_srgb`; try another `tonemap`. |
| A sprite should glow but doesn't | It, or a parent, lacks layer 2: use Selection: glowing. |
| Distortion pushes everything one way | The distortion layer has `hdr` on; it must be off. |
