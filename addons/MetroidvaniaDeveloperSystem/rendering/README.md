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
 |-- outlined characters, layer 4 (Outline) --------> SubViewport "outline"    (LDR, transparent)
 |-- CanvasLayers (HUD, menus): layer 20 (UI) ------> the screen, drawn on top
Render thread, every frame:
 world --blit(+backdrop)--> A --distortion--> B --bloom--> A --god rays--> B --grade--> A
   --display-space passes (outline, pixelate, posterize, CRT)--> ... --screen effects, crossfade--> output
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
- Passes before the grade work on the linear HDR picture; **display-space** passes (outline,
  pixelate, posterize, CRT) come after it and work on the finished sRGB picture. A Look that mixes
  them up lists a problem in the inspector.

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
| `core/mds_screen_effects.gd`, `core/mds_screen_effects_hooks.gd` | gameplay screen effects and their Gameplay Kit hooks |
| `passes/` | blit, grade, bloom, distortion, god rays, outline, pixelate, posterize, CRT, and the screen step (effects and crossfades) |
| `luts/`, `palettes/` | color lookup tables and palettes |
| `shaders/` | the compute shaders (`*.glsl`) and canvas shaders (`*.gdshader`) |
| `editor/mds_rendering_tools.gd` | the Rendering menu |

## Changing Looks: crossfades

Setting `MDSPipeline.asset` fades the new Look in over `transition_time` (0.8 s; 0 cuts). While it
fades both Looks run, so a fade costs about one more Look for that time. `switch_look(look, time)`
picks another time once; an `MDSPipelineZone` has its own `transition_time` (-1: the pipeline's).
The first Look of a run, and room changes that keep the Look, show at once. `transition_finished`
is emitted at the end. Fades use real time, so they play on through a pause or slow motion.

## Screen effects for gameplay

`MDSScreenEffects.of(node)` is the running pipeline's effects (with no pipeline, a stand-in that
does nothing, so calls are always safe):

```gdscript
var fx := MDSScreenEffects.of(self)
fx.hurt()                         # a red pulse at the edges
fx.flash(Color.WHITE, 0.2, 0.8)   # a flash (color, seconds, strength)
fx.impact(1.5, 0.4)               # colors split apart and settle
fx.set_desaturate(1.0, 0.5)       # drain color over 0.5 s (death, a memory, slow motion)
fx.set_low_health(0.8)            # a heartbeat at the edges until set back to 0
fx.clear()
```

`flash_scale` (0-1) tones flashes down for a "reduce flashing" option; `enabled = false` turns them
all off. **Scenes > Rendering > Add screen-effect hooks** adds an `MDSScreenEffectsHooks`, which
plays them from the Gameplay Kit by itself: hurt when the player loses health, the heartbeat below
`low_health_below` of full health, grey on death, an impact when a boss fight starts.

## Color lookup tables, grain and color split

`MDSGradePass.lut` grades with a color lookup table (LUT), the way artists grade in an image
editor: a strip of N tiles of N x N (1024 x 32). Paste `luts/lut_neutral_32.png` into a screenshot,
grade the picture in Photoshop, Krita or GIMP, crop the strip back out and use it; ready-made ones
are in `luts/` (warm sunset, cold night, sepia, bleach bypass, teal-orange). `lut_strength` blends
it in. `grain` adds moving film grain, `aberration` a lens color split at the edges.
`tools/srp/make_luts.py` makes the ready-made LUTs and palettes.

## Retro and style passes

Display-space passes, after the grade:

| Pass | What it does |
|---|---|
| `MDSOutlinePass` | a line around everything on the **Outline** layer (bit 4): mark the player, enemies and pickups with **Selection: outlined**. It adds the outline layer to the Look by itself |
| `MDSPixelatePass` | big square pixels (`pixel_size`) |
| `MDSPosterizePass` | fewer colors: `levels` per channel or a `palette` (a row of colors; `palettes/` has a handheld's four greens, 16 retro colors, six sepias), with ordered dithering (`dither_cell`: the pixel size before it) |
| `MDSCRTPass` | an old TV: curvature, scanlines, phosphor mask, dark corners, flicker (mask and flicker off at Low quality) |

Ready-made Looks that use them: **storybook** (warm LUT, soft glow, outlines), **old_film** (sepia,
grain, color split), **retro_crt** (pixels and a curved TV), **handheld_green** (four greens,
dithered).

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
the array. Add the pass to a Look before the grade pass; one that works on the finished picture
returns true from `is_display_space()` and goes after it.

A pass that needs a texture from the main thread (a `Texture2D` export) puts it in the frame's
globals in `gather(globals)` (`globals[global_key("lut")] = rd_texture(lut)`) and reads it back from
`ctx.globals` in `execute`. A pass that needs a render layer of its own returns it from
`required_layers()`.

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
