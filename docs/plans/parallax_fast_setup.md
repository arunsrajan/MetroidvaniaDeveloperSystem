# Plan: fast parallax setup (numbered-folder import, additive layers, parallax tester)

## Context
Users bring parallax art as folders of numbered images (`1.png` … `44.png`) and today build an
`MDSParallaxBackground` by hand: add 44 `MDSParallaxLayer`s, then set each one's picture, scroll,
horizon and scale in the Inspector. That is too slow. We add:
1. an importer that turns a numbered folder into a saved background scene with sensible defaults,
2. a per-layer additive blend (`blend_add`) that can be picked during import,
3. a **Parallax tester** window with a live preview, a simulated camera, and bulk layer editing.

Decisions (from the user): **1 = farthest** (matches `layers`, stored farthest first); **eased,
editable depth curve**; tester is a **resizable dialog window**; import output is a **saved
`.tscn`** (optionally written into a Parallax field).

## What exists (reuse, don't rebuild)
- `nodes/environment/mds_parallax_background.gd`: `layers` (farthest first; quad z = index, so
  **array order is the z-order**, no separate property), `add_picture()`, `layer_offset()`,
  `view_rect()`, `_build()`/`_update_params()`/`_tick()`, `to_data()`/`apply_data()` (from
  `MDSEnvironmentEffect`, already used for undo snapshots and copying layer resources).
- `nodes/environment/mds_parallax_layer.gd`: `MDSParallaxLayer.make(kind, settings)`.
- `shaders/environment/parallax_layer.gdshader`: one shader, no blend mode today. `blend_add`
  does **not** exist anywhere for parallax; other env shaders use `render_mode blend_add, unshaded`.
- `asset_packs/painted_parallax/backgrounds/*.tscn`: the target shape. Picture layers use
  `kind=PICTURE, color=WHITE, horizon=1.0, fill_below=false, haze=0, picture_scale = screen
  height / image height` (≈0.7197 for 900 px art at 648), a SKY layer first.
  `tests/test_painted_parallax.gd` already asserts that shape (sky first, nearer moves more).
- `MDSEnvironmentEffect.screen_height()` for the picture scale.
- UI: `MDSUi` (`ui/ui_util.gd`: `label`, `hint`, `button`, `scroll_content`, `popup_fitted`,
  `fit_dialog_height`, `field_option`, `parallax_field`), `MDSSidePanel` helpers (`row`, `field`,
  `grid`); `ui/decorate_dialog.gd` is the model for a `ConfirmationDialog` with a Preview custom
  action; `ui/map_import_dialog.gd` / `world_panel.gd` show the `EditorFileDialog` pattern
  (`FILE_MODE_OPEN_DIR`, `ACCESS_RESOURCES`).
- Room view: `room_view.gd` Effects section (~line 409, `_effect_box`), dialogs opened lazily
  like `open_decorate_dialog()` (~line 1726); `room_canvas.gd` `place_effect()` /
  `painter.add_effect()` and `selected_effect` (a dropped image already becomes a layer via
  `add_picture`, ~line 2840).
- MCP: **no tool creates parallax backgrounds** today. `mds_catalog` lists preset ids
  (`mds_mcp_tools_core.gd:100`); generic `mds_scene_create`/`mds_node_add`
  (`mds_mcp_tools_objects.gd`) could, but only one property set at a time. Area/room `parallax`
  values are set via `mds_area_set` / room values (`mds_mcp_tools_world.gd`).

## Design

### 1. Importer core — new `addons/MetroidvaniaDeveloperSystem/core/parallax_import.gd`
`class_name MDSParallaxImport` (static, no UI, testable headless).
- `numbered_images(dir: String) -> Dictionary` → `{files: PackedStringArray, skipped: [...],
  problems: [...]}`.
  - Accept basenames matching `^\d+$` with extension in `png, webp, jpg, jpeg, svg, tga, bmp`.
  - **Numeric sort** by `int(basename)` (so `2` < `10`), not lexicographic.
  - Non-numeric files (e.g. `bg.png`, `3.txt`, `.import`) go to `skipped`; duplicates of one
    number (`01.png` and `1.png`, or `1.png` and `1.webp`) go to `problems` and the first is kept.
  - Gaps (1, 2, 5) are fine: order is what counts.
- `Options` (Dictionary with defaults, shared by dialog and MCP):
  `far := 0.02, near := 0.6, curve := 1.6, vertical := 0.5, sky := true, blend_add := [] (layer
  numbers), name := folder name`.
- **Depth curve**: for n images at index i (0 = farthest), `t = i / (n-1)` (t = 1 when n = 1),
  `x = far + (near - far) * pow(t, curve)`; `scroll_scale = Vector2(x, x * vertical)`.
  curve 1 = linear; >1 bunches far layers (good with 44).
- **Per-layer properties** (via `MDSParallaxLayer.make(Kind.PICTURE, {...})`): `picture`,
  `color = WHITE`, `scroll_scale` (curve), `horizon = 1.0`, `fill_below = false`, `haze = 0`,
  `alpha = 1`, `autoscroll = 0` (motion: still; set in the tester), `repeat_x = true`,
  `picture_scale = screen_height() / texture height`, `blend_add` if its number is picked,
  `resource_name = "<number>"` (so lists and the Inspector show the file's number).
- **Sky** (option, default on): a `Kind.SKY` layer first, `scroll_scale = 0`, colors = average
  of the top and bottom pixel rows of image 1 (`Image` from the texture), as the painted pack
  does, so a taller view never shows a gap.
- `build(files, options, loader := Callable()) -> MDSParallaxBackground`: `preset = CUSTOM`,
  `layers` set once (one rebuild). `loader` defaults to `ResourceLoader.load`; tests pass an
  `ImageTexture` loader for files written to `user://`.
- `save(bg, path, overwrite) -> Error`: pack to `PackedScene` (root named from the folder),
  `ResourceSaver.save`. Default path: `<folder>/<folder_name>_parallax.tscn`.
- Bulk helpers (used by the tester and MCP):
  - `apply(layers, indices, prop, op, value)` with `op` in `set | add | multiply` for numbers
    and vectors (scroll_scale x/y separately), `set` for bools/colors/textures.
  - `redistribute(layers, indices, far, near, curve, vertical)`: re-applies the depth curve over
    just the chosen layers (in their order).

### 2. Additive blend
- `mds_parallax_layer.gd`: new `@export var blend_add := false` (setter `emit_changed()`), doc
  comment: "Adds its light to what is behind it (glows, light shafts, fog that brightens)".
- Shaders: move the body of `parallax_layer.gdshader` into new
  `shaders/environment/parallax_layer.gdshaderinc`; `parallax_layer.gdshader` becomes
  `shader_type canvas_item;` + include; new `parallax_layer_add.gdshader` adds
  `render_mode blend_add;` + the same include. (A `CanvasItemMaterial` can't be combined with a
  `ShaderMaterial`, so the blend must live in the shader.)
- `mds_parallax_background.gd`: `_build()` picks `shader("parallax_layer_add")` for
  `blend_add` layers; `_update_params()` swaps `m.shader` when a layer's `blend_add` changed
  (no full rebuild, materials stay the same count) before setting parameters.
- README layer list gets a `blend_add` bullet.

### 3. Import dialog — new `ui/parallax_import_dialog.gd`
`class_name MDSParallaxImportDialog extends ConfirmationDialog` (pattern of `decorate_dialog.gd`,
content in `MDSUi.scroll_content`, shown with `MDSUi.popup_fitted`).
- **Folder** line + Browse (`EditorFileDialog`, `FILE_MODE_OPEN_DIR`, `ACCESS_RESOURCES`). On
  pick: `numbered_images()`, then fill the list. If some images aren't imported yet, call
  `EditorInterface.get_resource_filesystem().scan()` and refill on `filesystem_changed`.
- **Layer list** (`Tree`, multi-select): columns `#`, thumbnail (`EditorResourcePreview`), file,
  computed scroll x, **Additive** checkbox column. Above it: **All / None / Invert** for the
  Additive column and a "Additive layers" text field taking ranges (`3-5, 40`) that ticks/stays in
  sync with the checkboxes. Skipped/duplicate files listed in a hint below.
- **Depth**: Far, Near, Curve, Vertical ratio spin boxes (scroll column updates live); **Add a
  sky** checkbox.
- **Save to** path (default from the folder) + overwrite confirm; **Use as Parallax of**:
  None / this room / this room's area / the world (when a world is open; writes the scene path
  with `world.set_room_value` / `set_area_value` / `set_setting`, as the Parallax fields do).
- OK → `build` + `save` → `EditorFileSystem.update_file`, status message, then opens the tester
  on the new scene ("Open the tester afterwards" checkbox, default on).
- Strings through `MDSUi.label/hint/button` and `title =` / `ok_button_text =` like other
  dialogs; any string constants marked `# l10n: text`.

### 4. Parallax tester — new `ui/parallax_tester.gd`
`class_name MDSParallaxTester extends AcceptDialog` (resizable window, "Save" as OK, plus
"Revert" and "Close" custom buttons). Opens on a scene path or on a live background node.
- **Preview** (left): `SubViewportContainer` → `SubViewport` → `Node2D` holding a working copy
  of the background (`MDSEnvironmentEffect.from_data(bg.to_data())`, so edits don't touch the
  file until Save) and a `Camera2D`. Optional room-size frame outline (`screen_height` × 16:9).
  - Needs one small addition to `MDSParallaxBackground`: a non-exported `var cover_view := false`
    ("covers the view as in the game, even in the editor"), used in `_tick()`'s `cover` choice;
    the tester sets it so the editor-hint rule (cover only the rectangle) doesn't clip the preview.
- **Camera** controls: Motion = Still / Pan left-right / Pan up-down / Circle / Figure-8; Speed
  (px/s); Range (px); Play/Pause; Zoom; drag in the preview moves the camera by hand (pauses
  motion); "Back to centre". Readout of camera position. `autoscroll` animates via `TIME` already.
- **Layer list** (right): `Tree` with `SELECT_MULTI`: eye (visible → alpha 0/restore, preview
  only), `#`, thumbnail, scroll x, additive. Selection buttons: **All, None, Invert, Range**
  field (`1-10, 40`), **Solo** (hide others in preview).
- **Bulk edit** for the selected layers (one row per property: value + op Set/Add/×, Apply):
  scroll x, scroll y, vertical ratio (y = x·r), horizon, picture scale, alpha, tint color, haze,
  autoscroll, repeat x, blend add (on/off). **Redistribute depth** (Far/Near/Curve over the
  selection). Calls `MDSParallaxImport.apply` / `redistribute`.
- **Undo** inside the tester: snapshot stack of `to_data()`; Ctrl+Z / Undo button restores with
  `apply_data()` (both already copy the layer resources).
- **Save**: write the working copy's layers back to the scene and `ResourceSaver.save`; when
  opened on a room's effect node, apply via `painter.checkpoint()` + `apply_data` so the Room
  view's undo covers it.

### 5. Imported backgrounds in the Room view's Effects dropdown
Today the Effects section (`room_view.gd` ~330-400) has a category `OptionButton`
(`Environment Effects`, `Gameplay Objects`) filling `effect_list`; items carry an id in their
metadata, dragging gives `{type: DRAG_EFFECT, effect: id}`, and `room_canvas.place_effect(id, p)`
→ `painter.add_effect(id, p)` places it (prefixed ids like `gameplay:` are already special-cased).
- **Library of imported backgrounds** in `MDSParallaxImport`: `library() -> PackedStringArray`
  / `add_to_library(path)` / `remove_from_library(path)`, kept in the project setting
  `metroidvania_developer_system/parallax/backgrounds` (saved with `ProjectSettings.save()`;
  missing files are dropped when read). The importer adds every scene it saves; the
  `asset_packs/painted_parallax/backgrounds/*.tscn` scenes are listed too when present.
- **New third category "Parallax backgrounds"** in the dropdown: one item per library scene
  (name = scene root name, icon = thumbnail of its nearest picture layer via
  `EditorResourcePreview`, falling back to `MDSEnvironment.icon("parallax")`, tooltip = path and
  layer count), id `parallax_scene:<res path>`. Item context menu (right-click): **Test…**,
  **Show in FileSystem**, **Remove from list**. A last item **Import numbered folder…** opens the
  import dialog. `fill_effect_list` becomes a method so it can be refilled.
- **Placing**: `room_canvas.place_effect()` handles the `parallax_scene:` prefix by calling new
  `MDSRoomPainter.add_parallax_scene(path, pos)`: loads the scene, makes an
  `MDSParallaxBackground` with `from_data(to_data())` (own copy of the layers, so room undo
  snapshots keep working; meta `mds_parallax_source = path`), `fit_room` on and fitted to the
  room's rectangle like `MDSEnvironment.build_parallax`, added to the effects group. Drag-and-
  drop and click-to-place both work through the existing paths; Ctrl+Z undoes it
  (`painter.checkpoint()` already called in `place_effect`).
- **After import** (dialog opened from the Room view): the dropdown switches to "Parallax
  backgrounds", refills, and selects the new item, so the next click in the room places it.
  Every open Room view refills on the importer's `library_changed` signal.

### 6. Entry points
- `room_view.gd` Effects section: buttons **Import parallax folder…** and **Test parallax…**
  (tests `canvas.selected_effect` if it's an `MDSParallaxBackground`, else asks for a `.tscn`),
  lazily created like `open_decorate_dialog()`.
- `ui_util.gd` `parallax_field` **+** menu: "Import numbered folder…" → dialog, then writes the
  saved path into that field (check the menu builder there when implementing).
- `plugin.gd`: an `EditorContextMenuPlugin` (FileSystem slot) adding **Import as parallax
  background…** on folders, and **Test parallax…** on `.tscn` files whose root is an
  `MDSParallaxBackground`. Removed in `_exit_tree`.

### 7. MCP — `mcp/tools/mds_mcp_tools_objects.gd` (next to the scene/node tools)
- `mds_parallax_import` (AUTHOR): `{folder, path, far, near, curve, vertical, sky, blend_add:
  [numbers], overwrite, use_for: {room|area|world}}` → `{path, layers: [{number, file, scroll,
  blend_add}], skipped, problems}`. Uses `MDSParallaxImport` only.
- `mds_parallax_edit` (AUTHOR): `{path, layers: "all" | [numbers] | "3-10", set: {prop: value},
  op: set|add|multiply, redistribute: {far, near, curve}}` → changed layer summary. Saves the
  scene; recorded in history like the other authoring tools.
- Descriptions < 500 chars (checked by `tests/test_mcp_schema.gd`). Mention both in the MCP
  server instructions' tool list only if that list names per-area tools (it doesn't today; skip).

### 8. Docs and l10n
- `README.md` → "Parallax backgrounds": new sub-bullets **From a numbered folder** (rules: numeric
  sort, 1 = farthest, curve formula + defaults, what each layer gets, sky, where it's saved),
  **Additive layers** (`blend_add`), **Parallax tester** (camera motion, bulk edits, undo, save),
  and the two MCP tools wherever MCP tools are listed. One line in
  `addons/MetroidvaniaDeveloperSystem/README.md` Atmosphere bullet.
- Regenerate `addons/MetroidvaniaDeveloperSystem/locale/mds.pot` with
  `godot --headless --path . --script res://tools/l10n/extract.gd`.

## Files
Add: `core/parallax_import.gd`, `ui/parallax_import_dialog.gd`, `ui/parallax_tester.gd`,
`shaders/environment/parallax_layer.gdshaderinc`, `shaders/environment/parallax_layer_add.gdshader`,
`tests/test_parallax_import.gd/.tscn`, `tests/test_parallax_tester.gd/.tscn`.
Change: `nodes/environment/mds_parallax_layer.gd`, `nodes/environment/mds_parallax_background.gd`,
`shaders/environment/parallax_layer.gdshader`, `ui/room_view.gd` (Effects dropdown category),
`ui/room_canvas.gd` (`parallax_scene:` in `place_effect`), `core/room_painter.gd`
(`add_parallax_scene`), `ui/ui_util.gd`, `plugin.gd`,
`mcp/tools/mds_mcp_tools_objects.gd`, `tests/test_parallax.gd`, `tests/test_mcp_tools_objects.gd`,
`README.md`, addon `README.md`, `locale/mds.pot`.
(All addon paths under `addons/MetroidvaniaDeveloperSystem/`.)

## Tests (headless runner; filter `parallax` picks up all four parallax test scenes)
- `test_parallax_import.gd`: write `10.png, 2.png, 1.png, bg.png, 01.png, 3.txt` to a `user://`
  temp dir with `Image.save_png` → files are `1, 2, 10` in that order, `bg.png`/`3.txt` skipped,
  `01` reported as duplicate. `build` (ImageTexture loader): sky first with scroll 0 and the
  image's edge colors; scroll x strictly rising, first = far, last = near, middle matches
  `far + (near-far)·t^curve`; y = x·vertical; `picture_scale = screen_height()/h`; horizon 1,
  fill_below off, haze 0; `resource_name` = number; picked numbers have `blend_add`; quads' z
  ascend with order. `save` → load → same layer count/values. `apply` set/add/multiply on a
  subset leaves others alone; `redistribute` over a subset. 44 images build in one rebuild.
- `test_parallax.gd` (+ `_blend`): a `blend_add` layer's material uses `parallax_layer_add`;
  toggling it swaps the shader without changing the material count; `to_data`/`apply_data`
  keep it; with a real renderer, the add shader compiles.
- `test_parallax_tester.gd`: open on a built background → working copy, file untouched; step
  the simulated camera → each layer's `offset` equals `layer_offset(layer, cam)`; `cover_view`
  quad encloses the view; select 3 layers + Apply scroll ×2 → only those change; Undo restores;
  Save writes the scene. Import dialog: set folder → list filled in numeric order; range
  `2-3` ticks Additive on those rows; OK builds the scene with them additive.
- Effects dropdown (in `test_parallax_import.gd`, using `MDSRoomCanvas` + painter as
  `test_parallax.gd::_canvas` does): after import the scene is in `library()` (and gone once its
  file is deleted); `MDSRoomView`'s "Parallax backgrounds" category lists it with id
  `parallax_scene:<path>`; `canvas._drop_data(p, {type: DRAG_EFFECT, effect: that id})` adds an
  `MDSParallaxBackground` to `painter.effects()` with the scene's layer count, its own layer
  copies, `mds_parallax_source` meta, fitted to the room; `painter.undo()` removes it.
- `test_mcp_tools_objects.gd`: `mds_parallax_import` on the temp folder returns the layers and
  saves; `mds_parallax_edit` with `layers: "2-3", set: {alpha: 0.5}`; `test_mcp_schema` keeps
  descriptions < 500.

## Verification
```
godot --headless --path . res://tests/run_all.tscn -- parallax
godot --headless --path . res://tests/run_all.tscn -- mcp_tools_objects
godot --headless --path . res://tests/run_all.tscn -- mcp_schema
godot --headless --path . --script res://tools/l10n/extract.gd -- --check
```
Then in the editor: right-click a folder of numbered images → Import as parallax background →
tick a few Additive → OK → tester opens; in the Room view the Effects dropdown's "Parallax
backgrounds" shows it, drag it onto a room; play Pan and Circle, select 10 layers, multiply scroll,
undo, save; set the scene as an area's Parallax and Play to see it in game.
