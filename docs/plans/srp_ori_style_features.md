# Plan: MDS-SRP, next features — the painted, luminous 2D look

## Context

MDS-SRP (`addons/MetroidvaniaDeveloperSystem/rendering/`) is a Unity-style scriptable render
pipeline for 2D: a Look (`MDSPipelineAsset`) lists render layers (SubViewports that share the
game's World2D, filtered by `visibility_layer`) and an ordered chain of compute passes
(`MDSRenderPass`) run on the render thread. It ships blit, distortion, bloom, god rays, grade
(tonemap, LUT, grain, color split), outline, pixelate, posterize, CRT, a screen step (crossfades
and gameplay effects), depth fog on `MDSDepthLayer` (a canvas shader), Looks per world, area,
room and `MDSPipelineZone`, and 11 ready-made Looks. Main is at 1014b15 (PR #58).

The goal of this plan is the rendering vocabulary of the big hand-painted Unity metroidvanias
(the Ori games are the usual reference): **deep layered parallax with depth of field and dark
foreground silhouettes, glowing light that lights the world around it, rim-lit characters,
lit atmospheric haze, wide soft bloom, reflective water, smooth color changes across space, and
light as a gameplay element.** These are general techniques; nothing here copies a specific
game's art, names, characters or levels. The new ready-made Looks get original names.

What the current pipeline cannot do, and why each needs new work:

| Wanted | What blocks it today |
|---|---|
| Blurred far backgrounds and foregrounds (depth of field) | All depth layers draw into the one `world` viewport: once flattened there is no depth to blur by. |
| Light that lights the scene, many soft lights, an ambient level per Look | Darkness is a subtractive `DirectionalLight2D` + a few `PointLight2D`s added by `MDSWorldGame`: per-room, not per-Look, no light buffer, costly with many lights. |
| Rim / back light on the player and enemies | No mask of "characters" except the outline layer; no light direction known to passes. |
| Lit haze, height fog, fog that glows near lights | Fog only per parallax layer, flat color, unaware of lights. |
| Very wide, soft glow | Bloom is two Gaussian rounds at half resolution: tight halos only. |
| Water that reflects and refracts | Distortion bends the picture; nothing mirrors it. |
| Moods that blend smoothly as you walk (not a fade in time) | A zone swaps the whole Look and crossfades both pipelines for 0.8 s; no blend by distance, no partial overrides. |
| Dark-to-bright adaptation | Exposure is a fixed number per Look. |
| Dash, burst and ability-pickup flourishes | Screen effects have flash, pulse, split, desaturate, heartbeat; no radial blur, zoom or streaks. |
| Seeing what a pass costs / what a layer holds | No GPU timings, no debug views, no GPU tests in CI. |

## Design principles (kept from the existing pipeline)

1. **A game without the new features renders exactly as now.** Every feature is a pass or a
   node you add; existing Looks are only changed by explicit migration (none planned).
2. **Main thread gathers, render thread draws.** New nodes send data through
   `MDSPipeline.set_global` / `gather(globals)`; passes never touch the scene tree.
3. **Compatibility renderer and headless keep working.** Where a cheap canvas-shader fallback
   exists (layer blur, fog, sway, Light2D-based lights) it is used when there is no
   RenderingDevice; otherwise the feature is simply off.
4. **Designer first**: every feature reachable from Scenes > Rendering, the Inspector, the Look
   fields, and MCP; every number has a sensible default and a tooltip in plain words.
5. **Cost visible and bounded**: each pass declares its texture budget and scales with
   `Quality`; nothing allocates per frame.

---

## Phase 0 — Infrastructure (everything later depends on it)

### 0.1 Render-context additions (`core/mds_render_context.gd`)
- `make_texture(size, format := RGBA16F, mips := 1)`: formats R16F / RG16F for masks and
  luminance, and mip chains for the new bloom and exposure.
- `shared: Dictionary` — named textures one pass publishes for later passes in the same frame
  (`&"bloom_mips"`, `&"light_buffer"`, `&"band_far"`…). Cleared each frame; a pass that reads a
  missing entry falls back (documented per pass). Lets atmosphere and lens flare reuse bloom's
  downsampled chain instead of recomputing it.
- `make_buffer(bytes)` / storage-buffer support, and `u_buf(binding, rid)` in `MDSRenderPass`,
  for variable-length lists (lights, water surfaces, god-ray sources).
- `scaled_size(scale: float)` helper for half / quarter resolution passes.

### 0.2 Pass base (`core/mds_render_pass.gd`)
- `resolution_scale` export (1, 0.5, 0.25) honoured by passes that opt in.
- `publishes() -> PackedStringArray` / `consumes()` declarations so
  `MDSPipelineAsset.get_problems()` can report "atmosphere wants bloom_mips: put bloom first".
- `stage() -> Stage` enum replacing the bool `is_display_space()` (kept as a wrapper):
  `COMPOSITE` (bands, lights), `HDR` (distortion, water, atmosphere, bloom, rays),
  `GRADE`, `DISPLAY` (outline, pixelate, CRT). Problems list checks order by stage.

### 0.3 GPU timing and debug views
- `MDSPipeline.profiling := false`: wraps each pass with `RenderingDevice` timestamp queries;
  results (ms per pass, texture memory) available as `get_stats()` and shown by a small
  `MDSPipelineStats` overlay (F-key toggle in debug builds, and in the Play-here launcher).
- `MDSPipeline.debug_view` (enum): Off, a named layer (`world`, `emissive`, `band_far`,
  `light_buffer`…), a pass's output (stop the chain after pass N), luminance / exposure heat map.
  Exposed in the Room view's Layers filter and through MCP. This is the frame-debugger analog
  and makes every later phase debuggable.

### 0.4 GPU tests in CI
- Today CI runs headless (no RenderingDevice), so passes are only checked for parameters.
  Add a second CI job that installs Mesa lavapipe (`mesa-vulkan-drivers`) and runs
  `tests/gpu/` under `xvfb-run` with `--rendering-driver vulkan`: each test renders a tiny
  fixture scene (64x64) through a Look, reads back the output texture and compares against a
  golden PNG with a tolerance (and writes a diff image as an artifact on failure).
- Golden images live in `tests/gpu/golden/`; `tools/srp/update_goldens.gd` rewrites them.
- Allowed to fail (non-blocking) for its first two weeks, then required.

**Exit criteria:** existing Looks render pixel-identical (goldens recorded from main before any
change); stats overlay shows every pass; lavapipe job green.

---

## Phase 1 — Look volumes: blend settings across space (URP Volume)

The single biggest robustness gain: Ori-style areas shift color *gradually* as the camera moves
(a warm clearing in a cold wood), and many later features (ambient light, fog, exposure) want
per-place values without building a whole new Look.

### 1.1 Overrides
- `MDSLookOverride` (Resource): a sparse set of `{pass_type, property, value}` plus Look-level
  values (`fog_color`, `ambient_color`, new phase-3/5 fields). Only ticked properties override
  (the Unity Volume "override checkbox" model). Inspector: a custom `EditorInspectorPlugin` with
  a tick per property, built from the passes' exported properties.
- Blending rules: floats, colors, vectors lerp; ints/enums/bools/textures switch at weight 0.5;
  LUTs blend by drawing both (grade gets `lut_b` + `lut_mix`).

### 1.2 Volumes
- `MDSLookVolume` (Area2D or a Rect2/Polygon property; no physics needed): `override`,
  `priority`, `weight` (0..1), `blend_distance` (px, soft edge), `global` (whole room).
- Each frame the pipeline takes the **camera centre** (not the player — works for cutscenes),
  computes every volume's weight (1 inside, falling to 0 over `blend_distance` outside, using
  distance to the shape), sorts by priority and applies overrides in order onto a *working copy*
  of the Look's values. Base values are cached once per Look so blending never accumulates
  error.
- Cost: CPU only, a few dozen property writes per frame; skipped when no volume weight changed.

### 1.3 Relationship to existing features
- `MDSPipelineZone` stays (it swaps passes, which a volume cannot add); docs say: *different
  passes → zone; different numbers → volume*.
- Area and room Looks keep swapping Looks. Add `look_override` per area/room in the MetDevSys
  panel (a global volume applied while in that room), so most rooms can share one Look and only
  tweak color.
- Crossfades: while two Looks fade, volumes apply to both.

### 1.4 Scripted blends
- `MDSPipeline.set_override(id, override, weight, time)` — drive a blend from code or an
  AnimationPlayer (time of day, a boss phase, a storm rolling in).
- `MDSLookBlendByFlag` node: weight follows a world flag or a 0..1 progress value — e.g. a
  "withered" vs "restored" override for an area once its quest is done (a core fantasy of the
  genre: you heal a region and its colors come back).

**Tests:** weight curve at the edges; priority order; enum switch at 0.5; base values restored
when leaving; no drift after 10 000 frames of oscillating weights; save/load of overrides.

---

## Phase 2 — Depth bands: depth of field and foreground silhouettes

### 2.1 Band render layers
- New visibility bits: **Far** (5), **Near** (6). New `MDSLayerDef`s `band_far`, `band_near`
  (HDR, transparent). The `world` layer becomes transparent when a Look has bands (the blit
  already supports drawing a background under it).
- `MDSDepthLayer` gets `band: Auto/Far/World/Near` — Auto from its `depth` (> 0.25 → Far,
  < -0.05 → Near; negative depth now means "in front of gameplay"). It sets its own
  `visibility_layer` to that band's bit alone (so the world viewport drops it) and carries the bit
  to its parents via `MDSRenderLayers.carry_to_parents` (parents keep bit 1, as today).
- `MDSParallaxBackground` layers: they are drawn by the background node itself, so a band split
  needs one child CanvasItem per band. Investigate first (spike, 1 day): either the background
  creates up to three draw children (far / world / near), or each `MDSParallaxLayer` gets a
  `band` field and the background groups them. Its "In Front" layers map to Near.
- Editor: Scenes > Rendering > **Selection: far band / near band / world band**, and
  **Assign bands from depth** for a whole room.

### 2.2 `MDSDepthCompositePass` (stage COMPOSITE, first pass)
- Inputs: `ctx.src` (world, premultiplied alpha), `band_far`, `band_near`, the backdrop.
- Per band: blur radius (separable Gaussian at half res for far; quarter res + upsample on
  Low), fog amount and color (from the Look, replacing the per-layer shader when bands are
  on), saturation, and for Near a **silhouette** mix toward a dark color with its own blur —
  the dark, out-of-focus foreground framing.
- Composites back to front: backdrop → far (blurred, fogged) → world → near (blurred,
  silhouetted). Publishes `band_far_blurred` (used by atmosphere and god-ray occlusion).
- Optional **focus follows camera zoom**: zooming in increases band blur.
- Fallback without RenderingDevice: `MDSDepthLayer.blur` drives a mip-LOD bias in
  `layer_fog.gdshader` (textures need mipmaps; the importer sets them on import).

### 2.3 Gotchas to handle explicitly
- An item and **all its parents** must share the band bit: a far layer placed under a node that
  is on World only must have the bit carried up (auto-tag already does this for MASKS; add the
  band bits to `MDSRenderLayers.MASKS`).
- A node that is both on World and Far would draw twice: bands are exclusive; the Rendering
  menu and `MDSDepthLayer` replace bit 1 rather than add to it.
- Emissive items inside a far band still glow, but their glow is not blurred by the band:
  acceptable; document it (or later: per-band emissive).
- Three viewports instead of one: measure fill-rate cost on the Mobile renderer; Low quality
  merges Near back into World (no near blur) to save a viewport.

**Tests:** band assignment from depth; parents get bits; world viewport excludes far items;
golden image of a 3-band fixture with blur 0 equals the non-band render.

---

## Phase 3 — 2D light buffer: light that lights the world

### 3.1 Layer and nodes
- New bit **Light** (7), layer `light` (HDR, transparent, optional `resolution_scale` 0.5).
  What draws on it is *light*, not picture: soft sprites, gradients, shapes.
- `MDSLight` (Node2D): radius, color, energy, falloff texture (default the soft radial one
  `MDSWorldGame.radial_light_texture()` already makes), flicker (amount, speed, seed), pulse,
  `cast_on_emissive`. Draws itself on the Light layer. Cheap: a sprite, so hundreds are fine.
- `MDSLightShape`: any polygon / texture as light (a shaft through a window, light pooling under
  a lamp).
- Emissive items can **also emit light** (`MDSRenderLayers.mark_emissive(item, light := true)`
  puts them on bit 7 too, so glowing mushrooms light the wall behind them).

### 3.2 `MDSLightPass` (stage COMPOSITE, after bands)
- `final = albedo * (ambient + light * light_strength) + emissive_passthrough`
  where `ambient` is the Look's (and volume-blended) `ambient_color` × `ambient_level`, and the
  emissive layer is excluded from darkening so glowing things stay bright in the dark.
- Bands: lights affect World fully, Far by `far_light_share` (default 0.3), Near not at all
  (silhouettes stay dark).
- Optional soft shadows (later sub-phase 3.4): an occluder mask layer (bit 8) and a 2D
  jump-flood / ray-march shadow per light in light space, capped to N shadowed lights; Low
  quality has none.
- Publishes `light_buffer` for rim light and atmosphere.

### 3.3 Integration with today's darkness
- `MDSWorldGame` darkness (subtractive DirectionalLight2D + PointLight2Ds) remains the
  Compatibility fallback. With a Look that has a light pass, room darkness maps to
  `ambient_level = 1 - darkness`, and light carriers (`light_groups`) get `MDSLight`s instead of
  `PointLight2D`s (same `light_look()` table). No room data changes.
- `MDSLights.light_at(pos) -> float` (main thread, CPU): sum of the lights' falloff at a point,
  for gameplay (3.5) and AI; uses a spatial hash updated when lights move.

### 3.4 Gameplay: light as a mechanic
- `MDSLightSensitive` (Area2D): signals `lit` / `unlit` when `light_at` crosses a threshold —
  platforms that appear only in light, thorny growth that retreats from it, enemies that flee it.
- Player light radius as an upgradeable stat (`MDSPlayer` stat `light_radius`), feeding the
  player's `MDSLight`; a "dark area" room flag sets ambient to near 0.

**Tests:** CPU `light_at` against analytic falloff; flicker deterministic with seed; darkness
mapping; golden image: ambient 0 + one light gives the expected radial falloff; emissive stays
at full brightness at ambient 0.

---

## Phase 4 — Rim and back light on characters

- New bit **Actor** (9) — the player, enemies, NPCs, pickups. `MDSRenderLayers.mark_actor`;
  `MDSPlayer`, `MDSEnemy` and pickups mark themselves when a pipeline runs (opt-out export).
  The Outline pass can read Actor instead of its own layer (setting), so one tag serves both.
- `MDSRimLightPass` (stage COMPOSITE, after lights): from the Actor mask's alpha, compute an
  edge (offset sample along the light direction); light direction per pixel = gradient of the
  blurred `light_buffer` (lights to the left rim the left edge) blended with the strongest
  god-ray source and a Look-level `key_light_direction`. Width, intensity, color (default: the
  local light's color), `backlight_boost` when the actor is darker than what is behind it — the
  glowing-outline-against-a-bright-sky effect.
- Writes HDR values, so bloom softens the rim.

**Tests:** rim appears only on the lit side of a test disc; zero when no lights and no key
light; actor tagging on spawn and respawn.

---

## Phase 5 — Atmosphere: lit haze, height fog, better light shafts

### 5.1 `MDSAtmospherePass` (stage HDR, after bloom so it can use `bloom_mips`)
- **Height fog** in world space (the camera transform arrives via globals): density falling
  off above `fog_height`, color gradient bottom → top, animated noise (two scrolling octaves)
  for drifting mist; band-aware (thicker on Far).
- **In-scattering**: fog brightened by a wide blur of the light buffer and emissive layer
  (from `bloom_mips`), so haze glows around lamps and shafts.
- **Sky gradient tint**: a vertical screen gradient multiplied/added (2–3 color stops), the
  painterly color ramp of big background vistas.
- Look fields (blendable by volumes): `fog_density`, `fog_height`, `fog_falloff`,
  `fog_noise`, `fog_wind`, `scatter`.

### 5.2 God rays v2 (`MDSGodRayPass`)
- Up to 4 sources (storage buffer) instead of "the one nearest the middle", each with color.
- Occlusion from `band_near` / an occluder layer: foreground foliage cuts the shafts.
- Directional mode for off-screen suns (a direction instead of a point).
- `MDSGodRaySource` gains `color`, `radius`, `directional`.

### 5.3 Light-catching dust
- `MDSDustMotes` environment effect (GPUParticles2D) drawn on Emissive with brightness
  modulated by the light buffer's value at its position (via a canvas shader reading a global
  screen texture the pipeline exposes, `RenderingServer.global_shader_parameter_set`). Motes
  sparkle only inside light shafts.

**Tests:** fog density curve; source list order and cap; golden image of a shaft occluded by a
near-band bar.

---

## Phase 6 — Water: reflection, refraction, caustics

- `MDSWaterSurface` node (or a new mode on `MDSWater`): a surface line and a rect. Sends up to
  8 surfaces per frame (screen-space rect, surface y, tint, clarity) in a storage buffer.
- `MDSWaterPass` (stage HDR, after distortion):
  - **Reflection** above-line content mirrored below the surface, faded with depth, wobbled by
    two noise octaves; fresnel-like mix (stronger at the surface).
  - **Refraction / tint** below: picture bent by noise, tinted and darkened with depth,
    `clarity` controlling how far you see.
  - **Surface line**: a bright HDR highlight band (glows through bloom), with ripples spawned by
    `MDSWaterSurface.splash(x, strength)` (a 1D height field simulated on the CPU, 64–128
    columns, uploaded per frame) — the player entering water, rain.
  - **Caustics**: animated pattern added to the underwater region and optionally projected onto
    walls via the light buffer.
- Integration: `MDSSwimZone` calls `splash` on enter/exit; existing `MDSWater` effect gets an
  "Use pipeline water" toggle.
- Fallback: today's distortion-based water.

**Tests:** height-field step stability (energy decreases); surface rect projection with a
moving camera; golden image of reflection with a known pattern.

---

## Phase 7 — Glow and exposure upgrades

### 7.1 Mip-chain bloom (`MDSBloomPass` v2)
- Progressive downsample (13-tap) to 6 mips and tent-filter upsample (the
  "Call of Duty / URP" bloom): wide, soft, stable under motion, cheaper than wide Gaussians.
- `mode: Classic | Wide` (Classic keeps today's look and stays the default for existing Looks
  so their goldens don't change). `scatter` (how far it spreads), `clamp` (fireflies),
  `knee`, per-band emissive weights.
- **Lens dirt** texture modulated by bloom (optional), **anamorphic streak** option (horizontal
  stretch of the bright mips).
- Publishes `bloom_mips`.

### 7.2 `MDSLensFlarePass` (stage HDR, optional)
- Ghosts and a halo built from a low bloom mip flipped through the screen centre, chromatic
  tint; `intensity` small by default; off on Low.

### 7.3 `MDSExposurePass` (eye adaptation)
- Average log luminance via mip reduction of a 64x64 luminance copy (center-weighted), adapted
  over time (`speed_up`, `speed_down`, separate so bright-to-dark is slower, like eyes), clamped
  to `[min_ev, max_ev]`; stored in a 1x1 persistent texture read by the grade pass
  (`exposure` becomes a multiplier on the adapted value). Resets on room change if the Look says
  so.

**Tests:** downsample/upsample energy conservation within tolerance; exposure converges toward
target and respects min/max; old Looks unchanged (Classic bloom golden).

---

## Phase 8 — Motion and gameplay screen effects

- `MDSScreenEffects` additions (all in the screen step, real time, respecting `enabled` and a
  new `motion_scale` accessibility option):
  - `radial_blur(center_world_pos, strength, time)` — a burst, a launch, an ability pickup.
  - `zoom_pulse(amount, time)` — a short punch-in.
  - `streak(direction, strength, time)` — directional motion blur for dashes.
  - `bullet_time(amount)` — desaturate + slight blur + vignette, eased (a slowed-time aim
    moment, already half-supported by `set_desaturate`).
  - `corruption(amount)` — animated noise tendrils creeping from the edges (danger areas,
    a corrupted region's border), blendable by volume.
- `MDSScreenEffectsHooks`: new hooks — dash / air-dash → streak; ability pickup → radial blur +
  flash + exposure bump; entering a dark area → short exposure dip; low health → existing
  heartbeat.
- **Wind** for foliage: Look/volume fields `wind_direction`, `wind_strength`, `gust`
  exported as global shader parameters; `sway.gdshader` (vertex shader) used by
  `MDSSwayingGrass`, `MDSHangingMoss` and a new "Selection: sways in wind" menu item; plus
  `player_push` (the player's screen position and velocity as globals) so plants bend away as you
  pass. Pure canvas shader: works on every renderer.

**Tests:** effect lifetimes and stacking; `motion_scale = 0` disables blur/zoom/streak but not
flashes; wind globals set and cleared on Look change.

---

## Phase 9 — Tools, MCP, Looks, docs, demo

### 9.1 Editor
- **Look preview in the editor**: a "Preview Look" toggle in the Room view that renders the
  current room through the chosen Look into a SubViewport (the pipeline gets an editor mode
  limited to a preview viewport; never touches the editor's main viewport). Spike first
  (RenderingDevice in `@tool` context, cleanup on scene switch). If the spike fails, fall back to
  "Screenshot through Look" (one-off render to an image).
- Rendering menu: Add light, Add light shape, Add Look volume, Add water surface,
  Selection: far / near / world band, Selection: actor, Selection: sways in wind, Assign bands
  from depth.
- Gizmos: volume blend-distance rings, light radius, water surface line, god-ray direction.
- MetDevSys panel: area/room `look_override` field; a "Mood" swatch strip per area (ambient,
  fog, tint) generated from its Look + override.

### 9.2 MCP (`mcp/tools/`)
- `render_looks` catalog lists override presets too.
- New tools: `srp_set_look_param` (Look/pass property), `srp_add_light`,
  `srp_add_volume`, `srp_assign_bands`, `srp_debug_view`, `srp_stats` (needs a running game:
  through the existing play-session bridge).
- Coverage table in `docs/mcp_coverage.md` updated.

### 9.3 New ready-made Looks (original names) and overrides
| id | Built from |
|---|---|
| `luminous_grove` | bands (far blur, dark near silhouettes), wide bloom, light buffer with low ambient, rim light, lit haze, warm LUT |
| `glowshroom_hollow` | very low ambient, many emissive-lights, cyan scatter, exposure adaptation |
| `misty_marsh` | heavy height fog with noise, soft god rays occluded by reeds, desaturated greens |
| `drowned_sanctum` | water pass, caustics, teal grade, slow wind |
| `ashen_heights` | ember lights, heat distortion, orange scatter, lens dirt |
| `stormy_ridge` | cold grade, strong wind, lightning hooks (flash + ambient spike) |
| overrides: `withered`, `restored`, `nightfall`, `golden_hour` | for volumes and flag blends |

Generated by `tools/srp/make_presets.gd` as today; `docs/srp_looks.png` regenerated (now
possible with the lavapipe job).

### 9.4 Demo and docs
- `examples/srp/srp_painted_demo.tscn`: one long room — a glowing grove → misty marsh volume →
  dark hollow needing the player's light → water pool — exercising every feature, with the stats
  overlay on.
- `rendering/README.md`: new sections per feature, the "zone vs volume" rule, the band
  setup checklist, a cost table per pass and quality, troubleshooting rows (e.g. "far layer
  drawn twice" → it is on World and Far).
- CHANGELOG entries per phase; README version bump at the end.

---

## Order, dependencies and size

```
P0 infrastructure ──┬─> P1 volumes ──────────────────────┐
                    ├─> P2 bands ──> P3 lights ──> P4 rim ├─> P9 tools/Looks/docs
                    └─> P7 bloom/exposure ──> P5 atmosphere┤
                                     P6 water ─────────────┤
                                     P8 motion/wind ───────┘
```

| Phase | Est. (focused days) | PR |
|---|---|---|
| 0 Infrastructure, stats, debug views, lavapipe CI | 4–5 | 1 |
| 1 Look volumes and overrides | 4 | 1 |
| 2 Depth bands, DoF, silhouettes | 5 (+1 spike) | 1–2 |
| 3 Light buffer, MDSLight, gameplay light (shadows as 3b) | 5 (+3 for shadows) | 2 |
| 4 Rim light | 2 | 1 |
| 7 Wide bloom, flare, exposure | 4 | 1 |
| 5 Atmosphere, god rays v2, dust | 4 | 1 |
| 6 Water | 4 | 1 |
| 8 Motion effects, wind | 3 | 1 |
| 9 Editor preview, tools, MCP, Looks, demo, docs | 6 (+1 spike) | 2 |

Each PR: feature + unit tests (headless, CPU-side) + GPU goldens (lavapipe) + README section +
CHANGELOG line; existing goldens must stay identical.

## Performance budget (target: 1080p, mid-range GPU, High quality)

| Item | Budget |
|---|---|
| Whole pipeline, `luminous_grove` | ≤ 3.0 ms GPU |
| Extra viewports (bands, light, actor) | ≤ 4 more, each skipped when the Look doesn't use it |
| Bands composite + DoF | ≤ 0.6 ms (half-res blur) |
| Light pass | ≤ 0.3 ms (+ ≤ 0.5 ms with 8 shadowed lights) |
| Wide bloom | ≤ 0.5 ms |
| Atmosphere | ≤ 0.4 ms |
| Water (≤ 8 surfaces) | ≤ 0.3 ms |

Low quality halves resolution of blur/fog/light passes and drops shadows, flare and dust;
Medium keeps everything at reduced sample counts. Measured with the Phase 0 stats overlay and
recorded in the README.

## Risks and mitigations

| Risk | Mitigation |
|---|---|
| Visibility-layer parent rule makes band/actor tagging fragile | Auto-tag carries all mask bits up; a validator ("World: this item is on Far but its parent X is not") in Check room and the debug view. |
| More SubViewports cost fill rate on Mobile | Every layer is created only when a Look's pass needs it (`required_layers`); Low merges bands; measured per phase. |
| Parallax backgrounds draw all layers from one node | Spike in Phase 2 before committing to the band API. |
| Editor preview with RenderingDevice in `@tool` code is unstable | Spike; fallback to one-off screenshot render. |
| Lavapipe output differs from real GPUs | Tolerances per test; goldens only from lavapipe; real-GPU check by hand per release. |
| Volume blending fights crossfades or scripts that set `get_active_asset()` values | Volumes write to a working copy from cached bases; documented: scripts use `set_override`, not raw writes, when volumes are present. |
| Photosensitivity (flashes, radial blur, flicker) | `flash_scale`, new `motion_scale`, light flicker capped by a global "reduce flicker" option; all exposed as one accessibility settings group. |
| Scope creep | Shadows (3b), lens flare and editor preview are separable and can be cut without blocking later phases. |

## Out of scope

Normal-mapped sprite lighting (Godot's Light2D with CanvasTexture normals already does it and
stays usable), 3D, skeletal deformation, a node-graph Look editor, and any engine (C++) changes.
