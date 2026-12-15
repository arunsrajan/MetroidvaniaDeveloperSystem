extends "res://tests/test_case.gd"
## MDS-SRP on different graphics cards ([MDSGpuTier], Ultra and Auto quality, the light pass's
## tiles and caps). Headless has no graphics card, so this checks the choices on the CPU; the
## pictures are checked by the GPU cases (tests/gpu: lights_many, lights_crowded and their
## untiled twins, which must look exactly the same; light_soft_shadows; bloom_wide_ultra).
## - the tier a kind of card gets, and the Mobile renderer's top;
## - the quality settings, Auto starting at the card's tier;
## - the Governor stepping down on slow frames, back up, and waiting longer after a failed try;
## - lights sent per quality, the tile lists (in order, conservative, overflowing);
## - what Ultra turns on (soft shadows, more samples, steadier bloom), the overlay's text.

func _run() -> void:
	_tiers()
	_settings()
	_governor()
	await _caps()
	_tiles()
	_ultra()

func _tiers() -> void:
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_DISCRETE) == MDSPipelineAsset.Quality.ULTRA, "a separate graphics card gets Ultra")
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_INTEGRATED) == MDSPipelineAsset.Quality.MEDIUM, "a built-in one gets Medium")
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_CPU) == MDSPipelineAsset.Quality.LOW, "software rendering gets Low")
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_VIRTUAL) == MDSPipelineAsset.Quality.LOW, "a virtual machine's card gets Low")
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_OTHER) == MDSPipelineAsset.Quality.MEDIUM, "an unknown kind gets Medium")
	check(MDSGpuTier.tier_for(MDSGpuTier.TYPE_DISCRETE, true) == MDSPipelineAsset.Quality.HIGH, "the Mobile renderer tops out at High")
	var info := MDSGpuTier.detect()
	check(info.has("tier") and info.has("vendor") and info.has("type_name"), "detect() describes the card")
	check(info["tier"] == MDSPipelineAsset.Quality.HIGH, "with no card to read (headless) the tier is High")
	check(MDSGpuTier.describe(info) == "GPU: unknown", "the overlay says when the card is unknown")
	check(MDSGpuTier.describe({"name": "Big Card", "type_name": "discrete", "api": "1.3"}) == "GPU: Big Card (discrete, 1.3)", "the overlay names the card")

func _settings() -> void:
	check(MDSPipeline.quality_index("ultra") == 4 and MDSPipeline.quality_index("Auto") == MDSPipeline.QUALITY_AUTO, "quality settings read ultra and auto")
	check(MDSPipeline.quality_index("low") == 1 and MDSPipeline.quality_index("high") == 3, "low and high read as before")
	var p := MDSPipeline.new()
	p.quality = 4
	check(p.get_quality() == MDSPipelineAsset.Quality.ULTRA, "the Ultra setting runs at Ultra")
	p.quality = MDSPipeline.QUALITY_AUTO
	check(p.get_quality() == p.get_gpu()["tier"], "Auto starts at the card's tier")
	p.auto_target_fps = 30.0
	check(p.get_governor().target_fps == 30.0, "Auto keeps the pipeline's target frame rate")
	p.free()
	check(MDSPipelineStats.text_of(null) == "MDS-SRP: off", "the overlay with no pipeline")

func _governor() -> void:
	var g := MDSGpuTier.Governor.new(MDSPipelineAsset.Quality.ULTRA, MDSPipelineAsset.Quality.ULTRA)
	check(g.quality == MDSPipelineAsset.Quality.ULTRA, "the governor starts at its tier")
	var changed := _feed(g, 1.0 / 30.0, 1.5)
	check(not changed and g.quality == MDSPipelineAsset.Quality.ULTRA, "slow frames while it settles don't count")
	changed = _feed(g, 1.0 / 30.0, 3.0)
	check(changed and g.quality == MDSPipelineAsset.Quality.HIGH, "two seconds of slow frames step it down")
	_feed(g, 1.0 / 60.0, 2.5)
	check(g.quality == MDSPipelineAsset.Quality.HIGH, "it doesn't step back up straight away")
	_feed(g, 1.0 / 60.0, 9.0)
	check(g.quality == MDSPipelineAsset.Quality.ULTRA, "after eight seconds on time it tries one step up")
	var wait := g.raise_after
	_feed(g, 1.0 / 30.0, 5.0)
	check(g.quality == MDSPipelineAsset.Quality.HIGH and g.raise_after > wait, "a try up that runs slow is undone and the next try waits longer")
	_feed(g, 1.0 / 60.0, 60.0)
	check(g.quality == MDSPipelineAsset.Quality.ULTRA, "it never goes past its tier")
	_feed(g, 1.0 / 60.0, 60.0)
	check(g.quality == MDSPipelineAsset.Quality.ULTRA, "and stays there while frames keep up")
	var low := MDSGpuTier.Governor.new(MDSPipelineAsset.Quality.LOW, MDSPipelineAsset.Quality.HIGH)
	_feed(low, 1.0 / 10.0, 30.0)
	check(low.quality == MDSPipelineAsset.Quality.LOW, "it never goes below Low")
	var held := MDSGpuTier.Governor.new(MDSPipelineAsset.Quality.HIGH, MDSPipelineAsset.Quality.HIGH)
	_feed(held, 1.0 / 60.0, 3.0)
	held.hold()
	_feed(held, 0.1, 1.5)
	check(held.quality == MDSPipelineAsset.Quality.HIGH, "a hitch while a new Look loads doesn't count")
	var start_low := MDSGpuTier.Governor.new(MDSPipelineAsset.Quality.ULTRA, MDSPipelineAsset.Quality.MEDIUM)
	check(start_low.quality == MDSPipelineAsset.Quality.MEDIUM, "it never starts above its top")

## Feeds [param g] frames of [param delta] for [param seconds]; true if the quality changed.
func _feed(g: MDSGpuTier.Governor, delta: float, seconds: float) -> bool:
	var changed := false
	var t := 0.0
	while t < seconds:
		changed = g.update(delta) or changed
		t += delta
	return changed

func _caps() -> void:
	check(MDSLights.cap_at(MDSPipelineAsset.Quality.LOW) == 64 and MDSLights.cap_at(MDSPipelineAsset.Quality.MEDIUM) == 128, "64 lights at Low, 128 at Medium")
	check(MDSLights.cap_at(MDSPipelineAsset.Quality.HIGH) == 256 and MDSLights.cap_at(MDSPipelineAsset.Quality.ULTRA) == 256, "256 at High and Ultra")
	var holder := Node2D.new()
	add_child(holder)
	for i in 150:
		var l := MDSLight.new()
		l.position = Vector2(i * 4, 100)
		l.radius = 20.0
		holder.add_child(l)
	await get_tree().process_frame
	var canvas := Transform2D.IDENTITY
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0, 64)["count"] == 64, "Low sends 64 of 150 lights")
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0, 128)["count"] == 128, "Medium sends 128")
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0)["count"] == 150, "High sends all 150")
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0, 9999)["count"] == 150, "no more than the buffer holds are asked for")
	holder.free()

func _light_data(lights: Array) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	for l: Array in lights:
		d.append_array([l[0], l[1], l[2], 1.0, 1, 1, 1, 1, 0, 0, 0, 0])
	return d

func _tiles() -> void:
	check(MDSLightPass.tile_grid(Vector2i(160, 90)) == Vector2i(10, 6), "a 160x90 buffer has 10x6 tiles")
	check(MDSLightPass.tile_grid(Vector2i(16, 16)) == Vector2i.ONE, "one tile for a 16x16 buffer")
	var size := Vector2i(160, 90)
	var screen := Vector2(320, 180)
	# Tile (0, 0) covers screen pixels about 0..32.
	var data := _light_data([[10, 10, 5], [200, 150, 10], [40, 10, 9], [300, 20, 400], [45, 45, 10]])
	var got := MDSLightPass.tile_lights(data, 5, Vector2i.ZERO, size, screen)
	check(got["lights"] == PackedInt32Array([0, 2, 3]) and not got["full"], "a tile lists the lights that reach it, in order")
	# Every pixel a light reaches is in a tile that lists it.
	var lit := _light_data([[123.4, 77.7, 21.0]])
	var ok := true
	for y in size.y:
		for x in size.x:
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(size) * screen
			if at.distance_to(Vector2(123.4, 77.7)) < 21.0:
				var t := MDSLightPass.tile_lights(lit, 1, Vector2i(x, y) / MDSLightPass.TILE, size, screen)
				ok = ok and t["lights"].has(0)
	check(ok, "no pixel a light reaches is left out of its tile's list")
	var crowd: Array = []
	for i in MDSLightPass.PER_TILE + 1:
		crowd.append([16, 16, 50])
	var full := MDSLightPass.tile_lights(_light_data(crowd), crowd.size(), Vector2i.ZERO, size, screen)
	check(full["full"] and full["lights"].is_empty(), "a tile with more lights than its list holds goes through every light")

func _ultra() -> void:
	var lp := MDSLightPass.new()
	check(lp.soft_shadow_at(MDSPipelineAsset.Quality.HIGH) == 0.0 and lp.soft_shadow_at(MDSPipelineAsset.Quality.ULTRA) == lp.soft_shadow_size, "soft shadows only at Ultra")
	check(lp.shadow_steps_at(MDSPipelineAsset.Quality.ULTRA) == 36 and lp.shadow_steps_at(MDSPipelineAsset.Quality.HIGH) == 24, "Ultra takes half again as many shadow samples")
	check(lp.tile_culling, "tiles are on by default")
	var bloom := MDSBloomPass.new()
	check(bloom.steady_at(MDSPipelineAsset.Quality.ULTRA) and not bloom.steady_at(MDSPipelineAsset.Quality.HIGH), "steadier bloom only at Ultra")
	check(bloom.mips_at(MDSPipelineAsset.Quality.ULTRA) == bloom.mips, "Ultra keeps the full bloom chain")
