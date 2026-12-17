extends RefCounted
## The GPU test cases: {name, look (an id, a path or an MDSPipelineAsset), setup (optional:
## func(fixture, pipeline), may await), frames (optional), check (optional: func(fixture,
## pipeline) -> String, a problem or "", after the picture)}.

static func cases() -> Array:
	var out: Array = []
	# Every ready-made Look on the fixture: they must keep rendering exactly the same.
	for id: String in MDSLooks.LOOKS:
		out.append({"name": "look_" + id, "look": id})
	out.append({"name": "off", "look": "none"})
	# Debugging (phase 0): debug views and GPU timings.
	out.append({"name": "debug_layer_emissive", "look": "default", "setup": _view.bind("layer:emissive")})
	out.append({"name": "debug_luminance", "look": "default", "setup": _view.bind("luminance")})
	out.append({"name": "debug_after_pass_0", "look": "default", "setup": _view.bind("pass:0")})
	out.append({"name": "profiling", "look": "default", "frames": 12, "setup": _profile, "check": _check_stats})
	# Look volumes (phase 1): a volume at full weight looks exactly like the setting built in.
	var tinted := MDSLooks.build("default")
	(tinted.get_pass(MDSGradePass) as MDSGradePass).tint = Color(1.2, 0.8, 0.6)
	(tinted.get_pass(MDSGradePass) as MDSGradePass).saturation = 0.6
	out.append({"name": "volume_direct", "look": tinted})
	out.append({"name": "volume_full", "golden": "volume_direct", "look": "default", "setup": _volume.bind(1.0, false)})
	out.append({"name": "volume_global", "golden": "volume_direct", "look": "default", "setup": _volume.bind(1.0, true)})
	out.append({"name": "volume_half", "look": "default", "setup": _volume.bind(0.5, false)})
	out.append({"name": "volume_far_away", "golden": "look_default", "look": "default", "setup": _volume_away})
	out.append({"name": "override_lut_half", "look": "default", "setup": _lut_half})
	out.append({"name": "override_withered", "look": "default", "setup": _scripted.bind("withered")})
	# Depth bands (phase 2): sharp bands look like no bands; blurred far and near bands.
	out.append({"name": "bands_none", "look": "default", "setup": _near})
	out.append({"name": "bands_sharp", "golden": "bands_none", "look": _bands(0.0, 0.0, 0.0, 0.0), "setup": _near})
	out.append({"name": "bands_blurred", "look": _bands(6.0, 10.0, 0.15, 0.6), "setup": _near})
	out.append({"name": "bands_far_only", "look": _bands(12.0, 0.0, 0.3, 0.0)})
	out.append({"name": "bands_low", "look": _bands(6.0, 10.0, 0.15, 0.6, MDSPipelineAsset.Quality.LOW), "setup": _near})
	out.append({"name": "bands_backdrop", "look": _bands(6.0, 10.0, 0.15, 0.6), "setup": _backdrop})
	# 2D lighting (phase 3): ambient 1 and no lights changes nothing; a dark room with lamps.
	out.append({"name": "light_neutral", "golden": "look_default", "look": _lit(1.0)})
	out.append({"name": "light_dark_lamps", "look": _lit(0.15), "setup": _lamps})
	out.append({"name": "light_shape", "look": _lit(0.15), "setup": _shape})
	out.append({"name": "light_shadows", "look": _lit(0.15, true), "setup": _shadowed})
	out.append({"name": "light_bands", "look": _lit(0.2, false, true), "setup": _lamps_near})
	out.append({"name": "light_glow_in_dark", "look": _lit(0.0)})
	# Rim light (phase 4): with no actors it changes nothing.
	out.append({"name": "rim_no_actors", "golden": "light_dark_lamps", "look": _rim(_lit(0.15)), "setup": _lamps})
	out.append({"name": "rim_lamps", "look": _rim(_lit(0.15)), "setup": _actor_lamps})
	out.append({"name": "rim_key_only", "look": _rim(MDSLooks.build("default"), 1.5, 0.0), "setup": _actor})
	out.append({"name": "rim_backlight", "look": _rim(MDSLooks.build("default"), 0.0, 2.0), "setup": _actor_dark})
	out.append({"name": "outline_actor", "look": _outline_actor(), "setup": _actor})
	# Phase 7: glow and exposure.
	out.append({"name": "bloom_classic", "golden": "look_default", "look": _bloom()})
	out.append({"name": "bloom_wide", "look": _bloom(MDSBloomPass.Mode.WIDE)})
	out.append({"name": "bloom_wide_tight", "look": _bloom(MDSBloomPass.Mode.WIDE, 0.2)})
	out.append({"name": "bloom_wide_low", "look": _bloom(MDSBloomPass.Mode.WIDE, 0.7, 0.0, MDSPipelineAsset.Quality.LOW)})
	out.append({"name": "bloom_anamorphic", "look": _bloom(MDSBloomPass.Mode.WIDE, 0.7, 1.0)})
	out.append({"name": "bloom_wide_shared", "look": _bloom(MDSBloomPass.Mode.WIDE), "setup": _view.bind("shared:bloom")})
	out.append({"name": "lens_flare_none", "look": _bloom(MDSBloomPass.Mode.WIDE), "setup": _bright_spot})
	out.append({"name": "lens_flare", "look": _flare(), "setup": _bright_spot})
	out.append({"name": "exposure_dark", "look": _exposure(_lit(0.15)), "setup": _lamps})
	out.append({"name": "exposure_clamped", "look": _exposure(_lit(0.0), 0.5)})
	# Phase 5: atmosphere and light shafts.
	out.append({"name": "rays_colored", "look": "default", "setup": _rays_colored})
	out.append({"name": "rays_directional", "look": "default", "setup": _rays_directional})
	out.append({"name": "rays_radius", "look": "default", "setup": _rays_radius})
	out.append({"name": "rays_unoccluded", "look": _rays_bands(0.0), "setup": _near_bar})
	out.append({"name": "rays_occluded", "look": _rays_bands(1.0), "setup": _near_bar})
	out.append({"name": "fog_low", "look": _air(MDSLooks.build("default"), 0.7, 110.0)})
	out.append({"name": "fog_none", "golden": "look_default", "look": _air(MDSLooks.build("default"), 0.0, 110.0)})
	out.append({"name": "fog_bands", "look": _air(_bands(6.0, 10.0, 0.0, 0.6), 0.5, 60.0), "setup": _near})
	out.append({"name": "fog_scatter", "look": _air(_lit(0.2), 0.6, 60.0, 3.0), "setup": _lamps})
	out.append({"name": "sky_gradient", "look": _sky()})
	out.append({"name": "dust_in_shaft", "look": _air(MDSLooks.build("default"), 0.0, 0.0), "setup": _dust})
	# Phase 6: water.
	out.append({"name": "water_none", "golden": "look_default", "look": _wet()})
	out.append({"name": "water_mirror", "look": _wet(), "setup": _pool.bind(false)})
	out.append({"name": "water_pool", "look": _wet(), "setup": _pool.bind(true)})
	out.append({"name": "water_splash", "look": _wet(), "setup": _splash})
	# Phase 8: motion and gameplay screen effects (held still with time_scale 0).
	out.append({"name": "fx_radial", "look": "default", "setup": _fx.bind("radial")})
	out.append({"name": "fx_zoom", "look": "default", "setup": _fx.bind("zoom")})
	out.append({"name": "fx_streak", "look": "default", "setup": _fx.bind("streak")})
	out.append({"name": "fx_bullet_time", "look": "default", "setup": _fx.bind("bullet")})
	out.append({"name": "fx_corruption", "look": "default", "setup": _fx.bind("corruption")})
	out.append({"name": "fx_exposure", "look": "default", "setup": _fx.bind("exposure")})
	out.append({"name": "fx_motion_off", "golden": "look_default", "look": "default", "setup": _fx.bind("motion_off")})
	out.append({"name": "exposure_bright", "look": _exposure(MDSLooks.build("default"))})
	# Per-object glow: only the eyes bloom, the halo stays outside the outline, a Look's groups
	# glow, a painted mask picks the parts, and without a pipeline the glow is drawn over the
	# picture.
	out.append({"name": "glow_none", "look": _lit(0.2), "setup": _creatures.bind(false)})
	out.append({"name": "glow_eyes_and_aura", "look": _lit(0.2), "setup": _creatures.bind(true)})
	out.append({"name": "glow_by_group", "look": _glow_look(), "setup": _creatures_grouped})
	out.append({"name": "glow_mask", "look": _lit(0.2), "setup": _creature_masked})
	out.append({"name": "glow_fallback", "look": "none", "setup": _creatures.bind(true)})
	# Graphics card tiers: 200 lights cut into tiles (the same picture as without tiles), a crowd
	# of big lights that overflows the tiles' lists, soft shadows and steadier bloom at Ultra.
	out.append({"name": "lights_many", "look": _lit(0.15), "setup": _many_lights})
	out.append({"name": "lights_many_untiled", "golden": "lights_many", "look": _untiled(_lit(0.15)), "setup": _many_lights})
	out.append({"name": "lights_crowded", "look": _lit(0.15), "setup": _crowded_lights})
	out.append({"name": "lights_crowded_untiled", "golden": "lights_crowded", "look": _untiled(_lit(0.15)), "setup": _crowded_lights})
	out.append({"name": "light_soft_shadows", "look": _ultra(_lit(0.15, true)), "setup": _shadowed})
	out.append({"name": "bloom_wide_ultra", "look": _bloom(MDSBloomPass.Mode.WIDE, 0.7, 0.0, MDSPipelineAsset.Quality.ULTRA)})
	# Normal mapping and bounce light: lamps on either side shade the creatures by which way they
	# face (made from their art, or a painted map), full size at Ultra; at Ultra glowing things
	# light what is around them.
	out.append({"name": "normals_off", "look": _lit(0.15), "setup": _shaded_creatures})
	out.append({"name": "normals_generated", "look": _normals(_lit(0.15)), "setup": _shaded_creatures})
	out.append({"name": "normals_ultra", "look": _ultra(_normals(_lit(0.15))), "setup": _shaded_creatures})
	out.append({"name": "normals_painted", "look": _normals(_lit(0.15)), "setup": _painted_normal_ball})
	out.append({"name": "bounce_ultra", "look": _ultra(_lit(0.2)), "setup": _creatures.bind(true)})
	# A boss fight in a real window (the boss moves demo's Showman), at two moments. Last: it
	# loads a whole game. Only with --fixed-fps 60, so the fight takes the same steps on each run.
	# Its code is loaded only when it runs, so the other cases start exactly as before.
	out.append({"name": "boss_fight_start", "look": "none", "frames": 2, "fixed_fps": true, "setup": _boss_fight.bind(45), "check": _check_boss})
	out.append({"name": "boss_fight_later", "look": "none", "frames": 2, "fixed_fps": true, "setup": _boss_fight.bind(240), "check": _check_boss})
	# The MDS 2.5D add-on: a 3D block and a glowing ball under the default Look (world and glow).
	out.append({"name": "mds25d_pipeline", "look": "default", "setup": _mds25d, "check": _check_mds25d})
	return out

## [param look] with an MDSRimLightPass after its light pass (or first).
static func _bloom(mode := MDSBloomPass.Mode.CLASSIC, scatter := 0.7, anamorphic := 0.0, quality := MDSPipelineAsset.Quality.HIGH) -> MDSPipelineAsset:
	var look := MDSLooks.build("default")
	look.quality = quality
	for p in look.passes:
		if p is MDSBloomPass:
			p.mode = mode
			p.scatter = scatter
			p.anamorphic = anamorphic
	return look

static func _flare() -> MDSPipelineAsset:
	var look := _bloom(MDSBloomPass.Mode.WIDE)
	var passes: Array[MDSRenderPass] = []
	for p in look.passes:
		passes.append(p)
		if p is MDSBloomPass:
			var f := MDSLensFlarePass.new()
			f.intensity = 0.6
			passes.append(f)
	look.passes = passes
	return look

## A very bright emissive spot off centre, for the flare's ghosts.
static func _bright_spot(fixture: Node, _pipeline: MDSPipeline) -> void:
	var spot := Polygon2D.new()
	spot.polygon = PackedVector2Array([Vector2(-6, -6), Vector2(6, -6), Vector2(6, 6), Vector2(-6, 6)])
	spot.position = Vector2(70, 40)
	spot.color = Color(6, 5, 3)
	fixture.add_child(spot)
	MDSRenderLayers.mark_emissive(spot)

## [param look] with an exposure pass before its grade.
## Adapts at once (the frames before the capture vary in number), so the golden is the settled exposure.
static func _exposure(look: MDSPipelineAsset, max_ev := 1.5, speed := 1000.0) -> MDSPipelineAsset:
	var passes: Array[MDSRenderPass] = []
	for p in look.passes:
		if p is MDSGradePass:
			var e := MDSExposurePass.new()
			e.max_ev = max_ev
			if speed > 0.0:
				e.speed_up = speed
				e.speed_down = speed
			passes.append(e)
		passes.append(p)
	look.passes = passes
	return look

static func _rays_colored(fixture: Node, _pipeline: MDSPipeline) -> void:
	fixture.ray_source.color = Color(1.0, 0.6, 0.3)
	var s := MDSGodRaySource.new()
	s.position = Vector2(60, 30)
	s.color = Color(0.4, 0.8, 1.0)
	s.strength = 1.5
	fixture.add_child(s)

static func _rays_directional(fixture: Node, _pipeline: MDSPipeline) -> void:
	fixture.ray_source.directional = true
	fixture.ray_source.direction = Vector2(0.5, 1.0)

static func _rays_radius(fixture: Node, _pipeline: MDSPipeline) -> void:
	fixture.ray_source.radius = 40.0

## Bands with light shafts the near band blocks by [param occlusion].
static func _rays_bands(occlusion: float) -> MDSPipelineAsset:
	var a := _bands(0.0, 0.0, 0.0, 0.0)
	for p in a.passes:
		if p is MDSGodRayPass:
			p.occlusion = occlusion
	return a

## A near-band bar across the shafts below the god-ray source.
static func _near_bar(fixture: Node, _pipeline: MDSPipeline) -> void:
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(200, 50), Vector2(300, 50), Vector2(300, 58), Vector2(200, 58)])
	bar.color = Color(0.1, 0.15, 0.1)
	fixture.add_child(bar)
	MDSRenderLayers.set_band(bar, MDSRenderLayers.NEAR)

## [param look] with an atmosphere pass before its grade.
static func _air(look: MDSPipelineAsset, density: float, height: float, scatter := 0.6) -> MDSPipelineAsset:
	var passes: Array[MDSRenderPass] = []
	for p in look.passes:
		if p is MDSGodRayPass:
			p.occlusion = 0.0
		if p is MDSGradePass:
			var air := MDSAtmospherePass.new()
			air.fog_density = density
			air.fog_height = height
			air.fog_falloff = 40.0
			air.scatter = scatter
			passes.append(air)
		passes.append(p)
	look.passes = passes
	return look

static func _sky() -> MDSPipelineAsset:
	var look := _air(MDSLooks.build("default"), 0.0, 0.0)
	for p in look.passes:
		if p is MDSAtmospherePass:
			p.sky_top = Color(0.6, 0.7, 1.3)
			p.sky_bottom = Color(1.3, 0.9, 0.6)
			p.sky_multiply = 1.0
			p.sky_add = 0.05
	return look

## Dust dots over the whole screen: only those in the light shaft show.
static func _dust(fixture: Node, _pipeline: MDSPipeline) -> void:
	var dust := Node2D.new()
	fixture.add_child(dust)
	for y in range(8, 180, 12):
		for x in range(6, 320, 14):
			var d := Polygon2D.new()
			d.polygon = PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)])
			d.position = Vector2(x + (y % 24) * 0.3, y)
			d.color = Color(1, 0.95, 0.85)
			dust.add_child(d)
			MDSRenderLayers.mark_dust(d)

## The default Look with a water pass after its distortion pass.
static func _wet() -> MDSPipelineAsset:
	var look := MDSLooks.build("default")
	var passes: Array[MDSRenderPass] = []
	for p in look.passes:
		passes.append(p)
		if p is MDSDistortionPass:
			passes.append(MDSWaterPass.new())
	look.passes = passes
	return look

## A pool over the lower half; [param moving]: refraction, swell and caustics too (else a still
## mirror).
static func _pool(fixture: Node, _pipeline: MDSPipeline, moving: bool) -> MDSWaterSurface:
	var w := MDSWaterSurface.new()
	w.position = Vector2(30, 112)
	w.size = Vector2(260, 68)
	if not moving:
		w.refraction = 0.0
		w.wave_height = 0.0
		w.caustics = 0.0
		w.reflection = 1.0
	fixture.add_child(w)
	w.set_physics_process(false) # the ripples stay as set up (frame counts vary)
	return w

static func _splash(fixture: Node, pipeline: MDSPipeline) -> void:
	var w := _pool(fixture, pipeline, true)
	w.splash(120.0, 250.0)
	w.splash(230.0, -150.0)
	for i in 20:
		w.step(1.0 / 60.0)

static func _fx(_fixture: Node, pipeline: MDSPipeline, kind: String) -> void:
	var fx := pipeline.effects
	fx.clear()
	match kind:
		"radial":
			fx.radial_blur(Vector2(250, 30), 1.0, 1.0)
		"zoom":
			fx.zoom_pulse(0.1, 1.0)
			fx.step(0.15)
		"streak":
			fx.streak(Vector2(1, -0.3), 1.0, 1.0)
		"bullet":
			fx.bullet_time(1.0, 0.001)
			fx.step(0.1)
		"corruption":
			fx.corruption(0.7, 0.001)
			fx.step(0.1)
		"exposure":
			fx.exposure_pulse(1.0, 1.0)
		"motion_off":
			fx.motion_scale = 0.0
			fx.radial_blur(Vector2(250, 30), 1.0, 1.0)
			fx.zoom_pulse(0.1, 1.0)
			fx.streak(Vector2.RIGHT, 1.0, 1.0)
			fx.step(0.15)
	fx.time_scale = 0.0

static func _rim(look: MDSPipelineAsset, key := 0.35, back := 0.8) -> MDSPipelineAsset:
	var rim := MDSRimLightPass.new()
	rim.key_strength = key
	rim.backlight = back
	rim.width = 2.0
	var passes: Array[MDSRenderPass] = []
	passes.append_array(look.passes)
	var at := 0
	for i in passes.size():
		if passes[i] is MDSLightPass or passes[i] is MDSDepthCompositePass:
			at = i + 1
	passes.insert(at, rim)
	look.passes = passes
	return look

static func _outline_actor() -> MDSPipelineAsset:
	var a := MDSLooks.build("storybook")
	(a.get_pass(MDSOutlinePass) as MDSOutlinePass).mask_layer = &"actor"
	return a

static func _actor(fixture: Node, _pipeline: MDSPipeline) -> void:
	fixture.figure.add_to_group(&"player")

static func _actor_lamps(fixture: Node, pipeline: MDSPipeline) -> void:
	_actor(fixture, pipeline)
	_lamps(fixture, pipeline)

## A dark figure against the bright sky.
static func _actor_dark(fixture: Node, pipeline: MDSPipeline) -> void:
	_actor(fixture, pipeline)
	var body: Polygon2D = fixture.figure.get_child(0)
	body.color = Color(0.08, 0.07, 0.1)
	fixture.figure.position = Vector2(60, -70)

## The default Look with an MDSLightPass (and bands, shadows) at ambient [param level].
static func _lit(level: float, shadows := false, bands := false) -> MDSPipelineAsset:
	var a := _bands(6.0, 10.0, 0.15, 0.6) if bands else MDSLooks.build("default")
	var lp := MDSLightPass.new()
	if shadows:
		lp.occluder_layer = &"occluder"
	var passes: Array[MDSRenderPass] = []
	passes.append_array(a.passes)
	passes.insert(1 if bands else 0, lp)
	a.passes = passes
	a.ambient_level = level
	if level < 1.0:
		a.ambient_color = Color(0.7, 0.8, 1.0)
	return a

static func _light(fixture: Node, at: Vector2, radius: float, color: Color, energy := 1.2) -> MDSLight:
	var l := MDSLight.new()
	l.position = at
	l.radius = radius
	l.color = color
	l.energy = energy
	fixture.add_child(l)
	return l

static func _lamps(fixture: Node, _pipeline: MDSPipeline) -> void:
	_light(fixture, Vector2(100, 125), 70.0, Color(1.0, 0.75, 0.45))
	var f := _light(fixture, Vector2(230, 100), 90.0, Color(0.5, 0.9, 1.0))
	f.flicker = 0.6
	f.seed = 3
	_light(fixture, Vector2(-500, 0), 50.0, Color.RED) # off the screen: left out

## 200 small lights of many colors in rows across the screen.
static func _many_lights(fixture: Node, _pipeline: MDSPipeline) -> void:
	for i in 200:
		var at := Vector2(8 + (i % 20) * 16, 10 + (i / 20) * 17)
		_light(fixture, at, 14.0 + (i % 7) * 3.0, Color.from_hsv(fmod(i * 0.137, 1.0), 0.7, 1.0), 0.5)

## 90 big lights over each other: every tile has more than its list holds.
static func _crowded_lights(fixture: Node, _pipeline: MDSPipeline) -> void:
	for i in 90:
		var at := Vector2(40 + (i % 10) * 26, 30 + (i / 10) * 14)
		_light(fixture, at, 200.0, Color.from_hsv(fmod(i * 0.071, 1.0), 0.5, 1.0), 0.04)

static func _normals(look: MDSPipelineAsset) -> MDSPipelineAsset:
	for p in look.passes:
		if p is MDSLightPass:
			p.normal_mapping = true
	look.normal_groups = PackedStringArray(["player", "boss"])
	return look

## The two creatures (groups player and boss) between a warm lamp on the left and a cold one on
## the right.
static func _shaded_creatures(fixture: Node, _pipeline: MDSPipeline) -> void:
	_creature(fixture, Vector2(70, 125), 3.0, null, "player")
	_creature(fixture, Vector2(230, 110), 5.0, null, "boss")
	_light(fixture, Vector2(20, 110), 130.0, Color(1.0, 0.7, 0.4), 1.6)
	_light(fixture, Vector2(300, 90), 150.0, Color(0.45, 0.7, 1.0), 1.6)

## A grey disc with a painted normal map of a ball, lit from the upper left.
static func _painted_normal_ball(fixture: Node, _pipeline: MDSPipeline) -> void:
	var n := 32
	var art := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var map := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := (Vector2(x, y) + Vector2(0.5, 0.5)) / (n / 2.0) - Vector2.ONE
			if v.length() > 1.0:
				continue
			var z := sqrt(maxf(1.0 - v.length_squared(), 0.0))
			art.set_pixel(x, y, Color(0.6, 0.6, 0.65))
			map.set_pixel(x, y, Color(v.x * 0.5 + 0.5, -v.y * 0.5 + 0.5, z * 0.5 + 0.5)) # OpenGL style: green up
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(art)
	s.position = Vector2(160, 100)
	s.scale = Vector2(3, 3)
	fixture.add_child(s)
	var nm := MDSNormalMap.new()
	nm.normal_texture = ImageTexture.create_from_image(map)
	s.add_child(nm)
	_light(fixture, Vector2(90, 40), 180.0, Color(1.0, 0.95, 0.85), 2.0)

static func _untiled(look: MDSPipelineAsset) -> MDSPipelineAsset:
	for p in look.passes:
		if p is MDSLightPass:
			p.tile_culling = false
	return look

static func _ultra(look: MDSPipelineAsset) -> MDSPipelineAsset:
	look.quality = MDSPipelineAsset.Quality.ULTRA
	return look

static func _lamps_near(fixture: Node, pipeline: MDSPipeline) -> void:
	fixture.add_near()
	_lamps(fixture, pipeline)
	_light(fixture, Vector2(25, 160), 80.0, Color(1, 0.5, 0.3), 2.0) # on the near bush: stays dark

static func _shape(fixture: Node, _pipeline: MDSPipeline) -> void:
	var s := MDSLightShape.new()
	s.polygon = PackedVector2Array([Vector2(130, 0), Vector2(170, 0), Vector2(220, 140), Vector2(120, 140)])
	s.color = Color(1.0, 0.9, 0.6, 0.8)
	s.energy = 1.5
	fixture.add_child(s)

static func _shadowed(fixture: Node, _pipeline: MDSPipeline) -> void:
	var l := _light(fixture, Vector2(160, 60), 150.0, Color(1.0, 0.9, 0.7), 1.6)
	l.shadows = true
	var box := Polygon2D.new()
	box.polygon = PackedVector2Array([Vector2(140, 90), Vector2(180, 90), Vector2(180, 105), Vector2(140, 105)])
	box.color = Color(0.3, 0.2, 0.15)
	fixture.add_child(box)
	MDSRenderLayers.mark_occluder(box)

## The default Look with an MDSDepthCompositePass first.
static func _bands(far_blur: float, near_blur: float, far_fog: float, silhouette: float, quality := MDSPipelineAsset.Quality.HIGH) -> MDSPipelineAsset:
	var a := MDSLooks.build("default")
	var c := MDSDepthCompositePass.new()
	c.far_blur = far_blur
	c.near_blur = near_blur
	c.far_fog = far_fog
	c.near_silhouette = silhouette
	if silhouette == 0.0:
		c.far_desaturate = 0.0
		c.near_desaturate = 0.0
	var passes: Array[MDSRenderPass] = [c]
	passes.append_array(a.passes)
	a.passes = passes
	a.quality = quality
	return a

static func _near(fixture: Node, _pipeline: MDSPipeline) -> void:
	fixture.add_near()

## A plain backdrop texture under everything (as an MDSBackdropView sends).
static func _backdrop(fixture: Node, pipeline: MDSPipeline) -> void:
	fixture.add_near()
	fixture.get_node("Sky").visible = false
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.3, 0.5))
	pipeline.set_background(ImageTexture.create_from_image(img))

static func _tint() -> MDSLookOverride:
	return MDSLookOverride.new().set_value("MDSGradePass", "tint", Color(1.2, 0.8, 0.6)).set_value("MDSGradePass", "saturation", 0.6)

static func _volume(fixture: Node, _pipeline: MDSPipeline, w: float, global: bool) -> void:
	var v := MDSLookVolume.new()
	v.override = _tint()
	v.position = fixture.SIZE / 2.0
	v.size = Vector2(100, 100)
	v.weight = w
	v.global_volume = global
	fixture.add_child(v)

static func _volume_away(fixture: Node, _pipeline: MDSPipeline) -> void:
	var v := MDSLookVolume.new()
	v.override = _tint()
	v.position = Vector2(5000, 0)
	v.blend_distance = 500.0
	fixture.add_child(v)

static func _lut_half(_fixture: Node, pipeline: MDSPipeline) -> void:
	var o := MDSLookOverride.new().set_value("MDSGradePass", "lut", load(MDSLooks.LUT_DIR + "lut_sepia.png"))
	pipeline.set_override(&"lut", o, 0.5)

static func _scripted(_fixture: Node, pipeline: MDSPipeline, id: String) -> void:
	pipeline.set_override(&"scripted", MDSLooks.build_override(id), 1.0)

static func _view(_fixture: Node, pipeline: MDSPipeline, view: String) -> void:
	pipeline.debug_view = view

static func _profile(_fixture: Node, pipeline: MDSPipeline) -> void:
	pipeline.profiling = true

static func _check_stats(_fixture: Node, pipeline: MDSPipeline) -> String:
	var stats := pipeline.get_stats()
	if not stats.has("total"):
		return "no GPU timings with profiling on (%s)" % stats
	for i in pipeline.get_active_asset().passes.size():
		var found := false
		for k: String in stats:
			if k.begins_with("%d " % i):
				found = true
		if not found:
			return "no timing for pass %d (%s)" % [i, stats.keys()]
	if not MDSPipelineStats.text_of(pipeline).contains("total"):
		return "the overlay doesn't show the total"
	return ""

const BOSS_FIGHT := "res://tests/gpu/gpu_boss_fight.gd"

static func _boss_fight(fixture: Node, pipeline: Object, ticks: int) -> void:
	await load(BOSS_FIGHT).call(&"play", fixture, pipeline, ticks)

static func _check_boss(fixture: Node, pipeline: Object) -> String:
	return await load(BOSS_FIGHT).call(&"check", fixture, pipeline)

## A 12 x 16 creature: a dark violet body with two bright eyes.
static func _creature_texture() -> ImageTexture:
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	for y in range(2, 16):
		for x in range(1, 11):
			if y < 4 and (x < 3 or x > 8):
				continue
			img.set_pixel(x, y, Color(0.32, 0.28, 0.55))
	for e in [Vector2i(3, 5), Vector2i(4, 5), Vector2i(7, 5), Vector2i(8, 5)]:
		img.set_pixel(e.x, e.y, Color(1.0, 0.95, 0.7))
	return ImageTexture.create_from_image(img)

static func _creature(fixture: Node, at: Vector2, size: float, profile: MDSGlowProfile, group := "") -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _creature_texture()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = at
	s.scale = Vector2(size, size)
	if not group.is_empty():
		s.add_to_group(group)
	fixture.add_child(s)
	if profile:
		var g := MDSGlow.new()
		g.profile = profile
		s.add_child(g)
	return s

## A small and a big creature in the dark, with or without their glow.
static func _creatures(fixture: Node, _pipeline: MDSPipeline, glowing: bool) -> void:
	var small := MDSGlowProfile.preset("player")
	small.light_radius = 0.0
	var big := MDSGlowProfile.preset("boss")
	big.pulse = 0.0
	big.light_radius = 0.0
	big.aura = 0.6
	_creature(fixture, Vector2(60, 125), 2.0, small if glowing else null)
	_creature(fixture, Vector2(230, 110), 4.0, big if glowing else null)

static func _glow_look() -> MDSPipelineAsset:
	var a := _lit(0.2)
	var boss := MDSGlowProfile.preset("boss")
	boss.pulse = 0.0
	a.glow_by_group = {&"player": MDSGlowProfile.preset("player"), &"boss": boss}
	return a

static func _creatures_grouped(fixture: Node, pipeline: MDSPipeline) -> void:
	_creature(fixture, Vector2(60, 125), 2.0, null, "player")
	_creature(fixture, Vector2(230, 110), 4.0, null, "boss")
	pipeline.apply_glows()

## A painted mask: only the right eye glows (and no aura).
static func _creature_masked(fixture: Node, _pipeline: MDSPipeline) -> void:
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	img.set_pixel(7, 5, Color(0.4, 1.0, 0.6))
	img.set_pixel(8, 5, Color(0.4, 1.0, 0.6))
	var p := MDSGlowProfile.preset("environment")
	p.strength = 4.0
	var s := _creature(fixture, Vector2(160, 110), 4.0, p)
	(s.get_child(0) as MDSGlow).mask = ImageTexture.create_from_image(img)

# The 2.5D case's code is in its own file, loaded only when the case runs: the add-on's scripts
# load MDSWorldGame and much of MDS with it, and loading them before the other cases changes
# look_glowshroom_hollow's picture (it does on main too, with any reference to MDSWorldGame here).
static func _mds25d(fixture: Node, pipeline: MDSPipeline) -> void:
	var s: Variant = load("res://tests/gpu/gpu_mds25d.gd")
	await s.setup(fixture, pipeline)

static func _check_mds25d(fixture: Node, pipeline: MDSPipeline) -> String:
	var s: Variant = load("res://tests/gpu/gpu_mds25d.gd")
	return s.check(fixture, pipeline)
