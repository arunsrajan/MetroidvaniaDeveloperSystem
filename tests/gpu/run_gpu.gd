extends Node
## GPU tests of MDS-SRP: renders the fixture scene through Looks on a real RenderingDevice and
## compares each picture with a golden PNG in tests/gpu/golden/. Needs Vulkan (CI uses Mesa's
## software driver, lavapipe):
## [codeblock]
## xvfb-run godot --path . --rendering-driver vulkan --resolution 320x180 res://tests/gpu/run_gpu.tscn
## xvfb-run godot --path . --rendering-driver vulkan --resolution 320x180 --fixed-fps 60 res://tests/gpu/run_gpu.tscn -- boss_fight
## [/codeblock]
## Cases marked [code]fixed_fps[/code] (the boss fight) play a game, so every frame must be one
## sixtieth of a second for them to take the same steps on each run, however slowly the software
## driver draws: they run only with [code]--fixed-fps 60[/code] (the second line) and are skipped
## otherwise. The other cases run without it, as their goldens were made.
## After "--": [code]--update[/code] writes the goldens instead (from lavapipe only), and a word
## keeps only the cases whose name contains it. A failure writes the picture and a diff image to
## tests/gpu/out/; with [code]--print-pictures[/code] it also prints the picture into the log as
## base64 PNG (between "PICTURE <name>" and "END PICTURE"), for when the uploaded pictures can't be
## fetched. Exits with 1 when a case failed.

const GOLDEN := "res://tests/gpu/golden/"
const OUT := "res://tests/gpu/out/"
## A pixel differs when a channel is off by more than this (of 255).
const PIXEL_TOLERANCE := 6
## A case fails when more than this share of its pixels differ.
const SHARE_TOLERANCE := 0.004
const Cases := preload("res://tests/gpu/gpu_cases.gd")

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var update := false
	var filter := ""
	for a in OS.get_cmdline_user_args():
		if a == "--update":
			update = true
		elif a == "--print-pictures":
			_print_pictures = true
		else:
			filter = a
	if not MDSPipeline.is_supported():
		printerr("run_gpu: no RenderingDevice (run with --rendering-driver vulkan, not headless)")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	# Looked at only when a case needs it: some Looks change with the time since the start.
	var fixed: Variant = null
	var failed: PackedStringArray = []
	var count := 0
	var skipped := 0
	for c: Dictionary in Cases.cases():
		if not filter.is_empty() and not String(c["name"]).contains(filter):
			continue
		if c.get("fixed_fps", false):
			if fixed == null:
				fixed = await frames_fixed(self)
			if not fixed:
				skipped += 1
				continue
		count += 1
		var got: Array = await _render(c)
		var img: Image = got[0]
		if not String(got[1]).is_empty():
			printerr("  FAIL: %s: %s" % [c["name"], got[1]])
			failed.append(c["name"])
			continue
		# A case may share another's golden: it must look exactly the same.
		var golden_path: String = GOLDEN + c.get("golden", c["name"]) + ".png"
		if update:
			if c.has("golden"):
				continue
			img.save_png(golden_path)
			print("  wrote %s" % golden_path)
			continue
		if not FileAccess.file_exists(golden_path):
			printerr("  FAIL: %s has no golden (run with -- --update)" % c["name"])
			_save_out(img, c["name"])
			failed.append(c["name"])
			continue
		var golden := Image.load_from_file(ProjectSettings.globalize_path(golden_path))
		var result := compare(img, golden)
		if result["ok"]:
			print("  ok   %s (%.3f%% differ)" % [c["name"], result["share"] * 100.0])
		else:
			printerr("  FAIL: %s: %s" % [c["name"], result["why"]])
			_save_out(img, c["name"])
			if result.has("diff"):
				(result["diff"] as Image).save_png(OUT + c["name"] + "_diff.png")
			failed.append(c["name"])
	if skipped > 0:
		print("  skipped %d case(s) that need --fixed-fps 60" % skipped)
	print("\n%d GPU case(s), %d failed%s" % [count, failed.size(), (": " + ", ".join(failed)) if not failed.is_empty() else ""])
	get_tree().quit(1 if not failed.is_empty() else 0)

var _print_pictures := false

## Writes a failed case's picture to tests/gpu/out/ (and the log, with --print-pictures).
func _save_out(img: Image, case_name: String) -> void:
	img.save_png(OUT + case_name + ".png")
	if _print_pictures:
		print("PICTURE %s\n%s\nEND PICTURE" % [case_name, Marshalls.raw_to_base64(img.save_png_to_buffer())])

## Whether every frame is one sixtieth of a second (--fixed-fps 60), looked at over a few frames.
static func frames_fixed(node: Node) -> bool:
	for i in 4:
		await node.get_tree().process_frame
		if absf(node.get_process_delta_time() - 1.0 / 60.0) > 0.00001:
			return false
	return true

## Builds case [param c] (fixture, pipeline, Look, its setup), waits for the picture to settle
## and returns [picture, problem from its "check" ("" none)].
func _render(c: Dictionary) -> Array:
	var fixture: Node2D = (load("res://tests/gpu/gpu_fixture.gd") as GDScript).new()
	add_child(fixture)
	var pipeline := MDSPipeline.new()
	pipeline.set(&"fixed_time", 1.0) # set(): older pipelines lack it
	pipeline.transition_time = 0.0
	pipeline.set(&"stats_key", KEY_NONE)
	var look: Variant = c.get("look", "default")
	pipeline.asset = look if look is MDSPipelineAsset else MDSLooks.resolve(String(look))
	fixture.add_child(pipeline)
	if c.has("setup"):
		await (c["setup"] as Callable).call(fixture, pipeline)
	for i in int(c.get("frames", 6)):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var problem := ""
	if c.has("check"):
		problem = await (c["check"] as Callable).call(fixture, pipeline)
	fixture.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return [img, problem]

## Compares two pictures: {"ok", "share" of pixels off, "why", "diff" image}.
static func compare(a: Image, b: Image) -> Dictionary:
	b.convert(Image.FORMAT_RGB8)
	if a.get_size() != b.get_size():
		return {"ok": false, "share": 1.0, "why": "size %s, golden %s" % [a.get_size(), b.get_size()]}
	var da := a.get_data()
	var db := b.get_data()
	var diff := Image.create(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8)
	var off := 0
	var n := a.get_width() * a.get_height()
	for i in n:
		var m := maxi(absi(da[i * 3] - db[i * 3]), maxi(absi(da[i * 3 + 1] - db[i * 3 + 1]), absi(da[i * 3 + 2] - db[i * 3 + 2])))
		if m > PIXEL_TOLERANCE:
			off += 1
			diff.set_pixel(i % a.get_width(), i / a.get_width(), Color(1, minf(m / 64.0, 1.0), 0))
	var share := float(off) / n
	return {"ok": share <= SHARE_TOLERANCE, "share": share, "diff": diff,
		"why": "%.2f%% of pixels differ by more than %d (allowed %.2f%%)" % [share * 100.0, PIXEL_TOLERANCE, SHARE_TOLERANCE * 100.0]}
