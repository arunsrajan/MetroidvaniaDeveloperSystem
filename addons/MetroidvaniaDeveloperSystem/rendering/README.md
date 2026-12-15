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
   `moonlit_caves`, `sunken_ruins`, `haunted_crypt`, `crisp_pixels`, the painted ones such as
   `luminous_grove` (see below), then your own Look files
   under **Your Looks**). Set **Render quality** if you want low-end machines covered, or **auto**
   to pick it from the player's graphics card (see [Graphics cards](#graphics-cards-quality-tiers)).
2. **Give areas their own Look**: Areas tab > select an area > **Look**. A room can override it
   (Inspect tab > **Look**), or say `none` for no pipeline there.
3. **Play** (Play from here, or the game scene). `MDSWorldGame` adds an `MDSPipeline` and swaps
   the Look as the player arrives in each room.
4. **Make things glow**: select sprites, then Scenes > Rendering > **Selection: glow (per
   object)**: only their glowing parts bloom (eyes, lanterns, runes), with a soft halo if you want
   one (see [Per-object glow](#per-object-glow-mdsglow)). The `luminous_grove`,
   `glowshroom_hollow` and `spirit_forest` Looks make the player, enemies, bosses and pickups glow
   by themselves. **Selection: glowing** still makes a whole sprite glow. Light-giving
   environment effects (light shafts, wisps, fireflies, embers, lava, lightning...) glow on their
   own. A modulate above 1 (3, 3, 3) makes a glow stronger.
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
| `core/mds_gpu_tier.gd` | `MDSGpuTier`: the quality for the graphics card, and the Governor that steps Auto down and up |
| `core/mds_normal_map.gd` | `MDSNormalMap`: which way an object's surface faces, for the light pass's normal mapping |
| `core/mds_render_context.gd`, `core/mds_render_pass.gd` | what passes share; the pass base class |
| `core/mds_render_layers.gd` | the layer bits and helpers to put nodes on them |
| `core/mds_looks.gd` | the ready-made Looks (saved to `presets/` by `tools/srp/make_presets.gd`) |
| `core/mds_god_ray_source.gd`, `core/mds_distortion_mask.gd`, `core/mds_depth_layer.gd`, `core/mds_pipeline_zone.gd` | nodes for levels |
| `core/mds_screen_effects.gd`, `core/mds_screen_effects_hooks.gd` | gameplay screen effects and their Gameplay Kit hooks |
| `passes/` | blit, grade, bloom, distortion, god rays, outline, pixelate, posterize, CRT, and the screen step (effects and crossfades) |
| `luts/`, `palettes/` | color lookup tables and palettes |
| `shaders/` | the compute shaders (`*.glsl`) and canvas shaders (`*.gdshader`) |
| `core/mds_look_override.gd`, `core/mds_look_volume.gd`, `core/mds_look_blend_by_flag.gd` | overrides and what blends them in |
| `core/mds_light.gd`, `core/mds_light_shape.gd`, `core/mds_light_sensitive.gd`, `core/mds_lights.gd` | 2D lights and light as gameplay |
| `core/mds_water_surface.gd`, `core/mds_dust_motes.gd`, `core/mds_wind.gd` | water, dust, wind |
| `core/mds_glow.gd`, `core/mds_glow_profile.gd`, `shaders/glow*.gdshader*` | per-object glow |
| `core/mds_pipeline_stats.gd` | the stats overlay (F9) |
| `editor/mds_rendering_tools.gd` | the Rendering menu |
| `editor/mds_srp_debugger.gd` | the Debugger tab |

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

## The painted look: depth, light, air and water

Six Looks put these together: **luminous_grove** (a glowing forest), **glowshroom_hollow** (a dark
cave lit by mushrooms), **misty_marsh** (thick lit fog), **drowned_sanctum** (water and caustics),
**ashen_heights** (warm haze, wide glow) and **stormy_ridge** (cold, windy, high contrast).
`examples/srp/srp_painted_demo.tscn` walks through a grove, a foggy marsh, a dark hollow with a
bridge that only exists in light, and a pool.

### Render layers

| Bit | Name | What draws there | Used by |
|---|---|---|---|
| 1 | World | everything, by default | every Look |
| 2 | Emissive | glowing things | bloom, god rays, atmosphere |
| 3 | Distortion | direction maps | distortion |
| 4 | Outline | outlined characters | outline |
| 5 | Far | distant background | depth composite (blur, fog) |
| 6 | Near | foreground in front of the gameplay | depth composite (blur, silhouette), god-ray occluders |
| 7 | Light | light shapes (`MDSLightShape`) | light pass |
| 8 | Occluder | what casts shadows | light pass |
| 9 | Actor | the player, enemies, NPCs | rim light |
| 10 | Dust | floating dust (`MDSDustMotes`) | atmosphere |
| 11 | Normal | which way surfaces face (`MDSNormalMap`) | light pass (normal mapping) |
| 20 | UI | CanvasLayers | the screen |

A layer's SubViewport exists only while the running Look has a pass that needs it, so a Look
without a light pass costs nothing for lights. Nodes in `actor_groups` (player, enemy, npc) are put
on the Actor layer by the pipeline (`auto_tag`).

### Volumes and overrides: changing part of a Look

An `MDSLookOverride` lists only the settings to change (`"MDSGradePass/tint"`,
`"MDSAtmospherePass/fog_density"`, `"look/ambient_level"`), like ticking "override" on a Unity
Volume. Three things blend one in:

- **`MDSLookVolume`** (Scenes > Rendering > **Add Look volume**): a box in the level. Its override
  fades in over `blend_distance` as the camera comes near; `global_volume` covers everywhere.
  Higher `priority` wins where volumes overlap.
- **`MDSLookBlendByFlag`**: follows a progress flag (a forest that heals as the story goes on), with
  `weight_when_on`/`weight_when_off` and `fade_time`.
- **A room's or an area's `look_override`** (Inspect tab and Areas tab, and over MCP).
- Scripts: `pipeline.set_override(&"night", override, 1.0, 2.0)` and `clear_override(&"night", 2.0)`.

Numbers, colors and vectors blend smoothly; on/off settings and choices switch at half weight.
**Volumes or zones?** An `MDSPipelineZone` swaps the whole Look (a crossfade, both Looks run while
it fades); a volume changes a few settings of the same Look, smoothly and for free. Use zones for a
different world, volumes for a different mood.

### Depth bands and depth of field (`MDSDepthCompositePass`)

Put distant backgrounds on **Far** and foreground plants and pillars on **Near** (Scenes >
Rendering > **Selection: far band** / **near band**, or set an `MDSDepthLayer`'s `band`; with AUTO,
a `depth` above 0.25 is Far and below 0 is Near). The pass blurs the far band (`far_blur`) and
fogs and desaturates it, and blurs and darkens the near band to a silhouette (`near_blur`,
`near_silhouette`, `silhouette_color`). `focus_follows_zoom` blurs less when the camera zooms in.

Checklist when a band looks wrong: the node **and every parent** must share the band's bit (the
menu items set the parents too); a Parallax2D draws all its children with one band, so split far
and near art into separate MDSDepthLayers; the Look must have a depth composite pass, which comes
first.

### 2D lighting (`MDSLightPass`)

A Look's `ambient_color` x `ambient_level` lights the whole world (1: the art as painted; 0.1 in a
dark cave). On top, **`MDSLight`** (Add light) is a round light with `radius`, `color`, `energy`,
`falloff`, `flicker` and `pulse`, and `shadows` (casts shadows from the **Occluder** layer, up to
`max_shadowed` lights, fewer steps at Low, soft at Ultra). Up to 256 lights are drawn (64 at Low,
128 at Medium; the nearest the screen's middle win): the light buffer is cut into 16x16 tiles and
each tile only goes through the lights that reach it (`tile_culling`; the picture is the same
without). **`MDSLightShape`** (Add light shape) is any polygon of
light: a window's glow, a beam. Glowing things on the emissive layer light their surroundings too.

Light can be gameplay: **`MDSLightSensitive`** measures the light at its place (`get_light()`,
`is_lit()`, `lit`/`unlit` signals) and can show or hide its `target`, or make it solid only when
lit (a bridge made of light). Put it **under** the node it controls: with no target it controls its
parent. `MDSLights.light_at(tree, point)` gives the light anywhere, on the CPU.

**Normal mapping** (`normal_mapping`, on in the Luminous Grove and Glowshroom Hollow Looks): a lamp
lights the side of an object that faces it and leaves the far side darker, so sprites look round
instead of flat. What faces where comes from an **`MDSNormalMap`** under the sprite or tile layer
(Scenes > Rendering > Selection: normal map), or from the Look's `normal_groups` (`player`,
`enemy`, `boss`), which the pipeline gives one each like the glowing groups (`mds_no_normal`
leaves one out). It uses a normal map painted like the sheet (OpenGL style, green up), named like
it with `_n` or `_normal` (`hero.png`, `hero_n.png`), or set in `normal_texture`; without one a
sprite's shape is made from its art: the outline rounded off over `bevel` pixels (`strength`), the
brightness as small bumps (`detail`). Tile layers need a painted map. `light_height` is how far
lamps sit in front of the picture (lower: the shading is stronger), `normal_strength` how much it
shows. Low skips it; at Ultra the light buffer is drawn at full size so the shading stays sharp.

**Bounce light** (`bounce_light`, Ultra only): glowing things (the emissive layer, so glows too)
spill their colour softly onto the walls and floor around them, `bounce_spread` wide. It is a blur
of the glow, so it goes through walls; keep it low where that shows.

### Rim and back light (`MDSRimLightPass`)

Characters on the **Actor** layer get a thin line of light on the side facing the key light
(`key_direction`, `key_strength`) and a glow around them when they stand in front of something
bright (`backlight`). `color_from_lights` takes the color of nearby lights, so the player picks up
the orange of a lantern.

### Atmosphere (`MDSAtmospherePass`) and light shafts

Height fog in world space (`fog_density`, `fog_height`, `fog_falloff`, two colors, drifting
`fog_noise` moved by `fog_wind`), thicker on the far band and clearer on the near band. The fog is
lit: it picks up the glow (`scatter`, from the bloom) and the lights (`light_scatter`), so a lantern
in mist makes a halo. A sky gradient (`sky_top`, `sky_mid`, `sky_bottom`) can tint the picture.
**`MDSDustMotes`** (Add dust motes) are floating specks that only show where light is.

`MDSGodRaySource` now does up to four sources at once, each with a `color` and `radius`, or
`directional` (sunlight through a canopy from one `direction`). The near band blocks the shafts
(`occlusion`), so leaves in front cut them into beams.

### Water (`MDSWaterPass`)

**`MDSWaterSurface`** (Add water surface; an `MDSWater` with `pipeline_water` on makes one by itself) is
a rectangle of water: it reflects what is above it (`reflection`), bends what is behind it
(`refraction`), gets darker with depth (`clarity`, `deep_color`), and has a glowing surface line and
moving caustics. Its surface is a row of springs: `splash(x, strength)` makes ripples that travel
and fade (`stiffness`, `damping`, `spread`); `MDSSwimZone` splashes when something enters or
leaves. Up to 8 surfaces on screen. Put the pass after the distortion pass.

### Glow and exposure

- **`MDSBloomPass`** `mode = WIDE` is a mip-chain glow: wide, soft halos (`scatter`, `mips`, `knee`,
  `clamp_max` against fireflies, `anamorphic` for a horizontal stretch, `lens_dirt`). CLASSIC is
  the old one and stays the default.
- **`MDSLensFlarePass`**: ghosts and a halo from bright spots (off at Low quality).
- **`MDSExposurePass`**: eye adaptation. Going from a dark cave into daylight the picture is too
  bright for a moment, then settles (`key`, `compensation`, `min_ev`/`max_ev`, `speed_up`,
  `speed_down`, `center_weight`). `reset_on_room_change` skips the adaptation on a room change.

### Per-object glow (`MDSGlow`)

Glow part by part, on anything: the player's eyes and a halo around them, an enemy's markings, a
boss's aura, glowing plants and lamps, in the spirit of the glowing forests of painted
metroidvanias.

- **`MDSGlow`** goes under a `Sprite2D`, an `AnimatedSprite2D` or a `TileMapLayer` (Scenes >
  Rendering > **Selection: glow (per object)**). It draws a copy of the object, kept in step every
  frame (animation frame, flip, position, depth, fading), on the emissive layer only: the object
  stays exactly as painted, and only its glowing parts bloom. The halo is drawn **outside** the
  outline, so the object is never tinted.
- **Which parts glow**: a glow mask, a copy of the sprite sheet keeping only the glowing parts and
  transparent elsewhere, named like the sheet with `_glow` added (`hero.png` and `hero_glow.png`),
  or set in `mask`. **Selection: make glow masks** writes one to start from (the brightest pixels)
  for you to paint over. Without a mask, the pixels brighter than `bright_threshold` glow.
- **`MDSGlowProfile`**: how strongly (`strength`), in its own colour or the profile's
  (`art_color`), the halo (`aura`, `aura_size`), a slow `pulse`, the light it throws on what is
  around it (`light_radius`, `light_energy`: this light doesn't count for gameplay light, so a
  glowing player isn't always "in the light"), and `self_lit` (its glowing parts are not darkened in
  dark Looks). `MDSGlowProfile.preset()` makes `player`, `enemy`, `boss` (strong but restrained:
  a big sprite with a big halo floods the screen), `pickup` and `environment`.
- **A Look's glowing groups**: `MDSPipelineAsset.glow_by_group` gives whole groups a profile
  (`player`, `enemy`, `boss`, `pickup`...). The pipeline adds a glow to each member's sprite (the
  member itself, or its first sprite two levels down), changes it with the Look, and takes it
  away when the Look has none. A sprite with an `MDSGlow` of its own, or a member of the group
  `mds_no_glow`, is left alone.
- **Without a pipeline** (the Compatibility renderer, or a world without a Look), a glow is added
  straight over the picture instead, softer and without bloom (`fallback`, `fallback_strength`), so
  the game still glows. A Look's glowing groups still glow there.
- A tile layer's glow has no halo (tiles would show their edges); scene tiles are left out of its
  copy.

### Motion effects and wind

`MDSScreenEffects` has more: `radial_blur(at, strength)`, `zoom_pulse(amount)`, `streak(direction)`
(a dash), `bullet_time(amount)`, `corruption(amount)` (a decay tint at the edges, its color from
`corruption_color`) and `exposure_pulse(stops)`. `motion_scale` tones the moving ones down for a
reduce-motion option, as `flash_scale` does flashes. `MDSScreenEffectsHooks` can streak on dashes
(`streak_on_dash`), burst on ability use (`burst_on_ability`) and dip when entering a darker room
(`dip_on_darker_room`).

**Wind**: a Look's `wind_direction`, `wind_strength` and `gust` reach every shader through the
global shader parameter `mds_wind` (`MDSWind`). **Selection: sways in wind** puts the sway shader on
sprites so grass and leaves move with it and bend away from the player; MDS grass and moss follow
the Look's wind with `follow_look_wind`.

### Tools

- **Rendering menu**: far, near and world bands, actor, sways in wind; add light, light shape, Look
  volume, water surface, dust motes. All undoable.
- **Debugger tab** (Godot's Debugger > MDS-SRP while the game runs): per-pass GPU times, layer
  sizes, debug views (luminance, any render layer, any texture a pass shares such as the light
  buffer or bloom mips, the picture after any pass) and profiling on and off.
  `debug_view` on `MDSPipeline` does the same from a script; F9 shows the stats on screen.
- **MCP**: `mds_srp_set_look_param`, `mds_srp_add_volume`,
  `mds_srp_assign_bands`, `mds_srp_debug_view`, `mds_srp_stats`; per-object glow (a preset or a
  profile file, tuned on the spot, its mask written beside the sheet) and normal maps with
  `mds_srp_object`; a Look's `glow_by_group` and `normal_groups` with `mds_srp_look_groups`;
  quality on the world or a scene's pipeline (Auto and its frame rate) with `mds_srp_quality`; the
  graphics card and the quality Auto picks with `mds_srp_gpu`; `look_override` on areas and rooms; the
  `render_looks` catalog lists Looks and override keys.

### Graphics cards (quality tiers)

Quality runs from Low to **Ultra**. Ultra is High plus soft shadows (`MDSLightPass.soft_shadow_size`:
how big lights are, so shadows blur the farther they fall from what casts them, with half again as
many samples), normal mapping drawn at full size, bounce light, and steadier wide bloom (the first step down weighs bright specks less, so small
bright pixels on moving sprites don't flicker).

**Auto** (`MDSPipeline.quality` 5, world setting `render_quality` = `auto`) picks the quality from
the graphics card (`MDSGpuTier`): a separate NVIDIA, AMD or Intel Arc card gets Ultra, one built
into the processor Medium, software rendering or a virtual machine Low, and the Mobile renderer
tops out at High. Godot tells a game the kind of card, its maker and name, but not its speed, so
the guess is coarse; `MDSGpuTier.Governor` corrects it: two seconds of frames slower than
`auto_target_fps` (60) step the quality down one level, and after eight seconds on time it tries
one level back up (never above the card's tier), waiting twice as long after a try that had to be
undone. `quality_changed` says when it steps. The stats overlay (F9) shows the quality and the
card. Features of one maker's cards (DLSS, FSR, ray tracing) aren't open to a Godot 2D game, so
every tier runs the same shaders on any card that has Forward+ or Mobile; the Compatibility
renderer still draws without the pipeline, with the glow's fallback.

### What it costs

Each feature runs only while the Look has its pass, and its layers exist only then. Rough order,
cheapest first: rim light, exposure, water (only where water is on screen), depth composite (blurs
at half size), atmosphere, light pass (more with shadowed lights), wide bloom, lens flare. Turn
**profiling** on and read the Debugger tab for numbers on your machine; Low quality lowers sample
counts and drops shadows, flare and dust; Ultra costs the most (soft shadows sample three times per
step).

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
| A far or near band item isn't blurred | A parent lacks the band's bit (use the menu items, which set parents), or the Look has no depth composite pass. |
| Everything is dark with a light pass | The Look's `ambient_level` is low and no lights are near; that is the point in a cave, raise it elsewhere. |
| A light-sensitive node hides the whole level | `MDSLightSensitive` with no target controls its parent: put it under the node it should control. |
| The picture slowly brightens or darkens | The exposure pass adapting; lower `max_ev`/raise `min_ev`, or remove it. |
| Volumes have no effect | Its override's keys name a pass the running Look doesn't have (the inspector lists such problems). |
| Grass doesn't sway | The Look's `wind_strength` is 0, or the plugin has not written the `mds_wind` shader globals (re-enable the plugin). |
| Inspector says a pass consumes something before it's published | Move the pass after the one that publishes it (bloom before atmosphere and lens flare, light before rim light). |
