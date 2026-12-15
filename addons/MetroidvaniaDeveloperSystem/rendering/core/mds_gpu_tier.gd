class_name MDSGpuTier
extends RefCounted
## Picks an MDS-SRP quality for the graphics card the game runs on (the pipeline's "Auto"
## quality), and steps it down when frames run slow ([MDSGpuTier.Governor]).
##
## Godot tells a game what kind of card it has (a separate card, one built into the processor,
## software rendering), its maker and name, but not how fast it is or how much memory it has.
## So the guess is coarse: a separate NVIDIA, AMD or Intel Arc card gets Ultra, a built-in one
## Medium, software rendering Low, and the Governor corrects it from the frame time.

## [method RenderingServer.get_video_adapter_type] values.
const TYPE_OTHER := 0
const TYPE_INTEGRATED := 1
const TYPE_DISCRETE := 2
const TYPE_VIRTUAL := 3
const TYPE_CPU := 4
const TYPE_NAMES := ["other", "integrated", "discrete", "virtual", "software"]
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]

## The quality for a card of [param adapter_type] (see the TYPE_ constants). [param mobile]: the
## Mobile renderer, which tops out at High.
static func tier_for(adapter_type: int, mobile := false) -> int:
	var q: int
	match adapter_type:
		TYPE_DISCRETE:
			q = MDSPipelineAsset.Quality.ULTRA
		TYPE_INTEGRATED, TYPE_OTHER:
			q = MDSPipelineAsset.Quality.MEDIUM
		_: # virtual machines and software rendering
			q = MDSPipelineAsset.Quality.LOW
	if mobile:
		q = mini(q, MDSPipelineAsset.Quality.HIGH)
	return q

## The card this game runs on: {"vendor", "name", "type" (a TYPE_ constant), "type_name", "api",
## "mobile", "tier"}. Without a display (headless) everything is empty and the tier is High.
static func detect() -> Dictionary:
	var info := {"vendor": RenderingServer.get_video_adapter_vendor(), "name": RenderingServer.get_video_adapter_name(),
		"type": int(RenderingServer.get_video_adapter_type()), "api": RenderingServer.get_video_adapter_api_version(),
		"mobile": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "mobile"}
	info["type_name"] = TYPE_NAMES[info["type"]] if info["type"] >= 0 and info["type"] < TYPE_NAMES.size() else "other"
	if str(info["name"]).is_empty():
		info["tier"] = MDSPipelineAsset.Quality.HIGH
	else:
		info["tier"] = tier_for(info["type"], info["mobile"])
	return info

## One line about [param info] (from [method detect]) for the stats overlay.
static func describe(info: Dictionary) -> String:
	if str(info.get("name", "")).is_empty():
		return "GPU: unknown"
	return "GPU: %s (%s, %s)" % [info["name"], info.get("type_name", "other"), info.get("api", "")]

## Steps the quality down when frames take longer than [member target_fps] allows, and back up
## (never past [member ceiling]) once they keep up again. Feed it each frame's real time with
## [method update]. Waits longer before each new try up after a try up that had to be undone.
class Governor extends RefCounted:
	## The quality now (an [enum MDSPipelineAsset.Quality]).
	var quality: int = MDSPipelineAsset.Quality.HIGH
	## The highest it goes (the card's tier).
	var ceiling: int = MDSPipelineAsset.Quality.HIGH
	## Frames per second it keeps.
	var target_fps := 60.0
	## Seconds of slow frames before stepping down.
	var drop_after := 2.0
	## Seconds of frames on time before trying one step up (doubles after a failed try, to 64).
	var raise_after := 8.0
	## Seconds ignored after a start or a change (loading, shaders compiling).
	var settle := 2.0
	## The smoothed frame time, in seconds.
	var frame_time := 0.0
	var _slow := 0.0
	var _ok := 0.0
	var _wait := 0.0
	var _since_raise := INF

	func _init(start := MDSPipelineAsset.Quality.HIGH, top := MDSPipelineAsset.Quality.HIGH) -> void:
		ceiling = top
		quality = mini(start, top)
		_wait = settle

	## Starts over at [param start] (a new Look, a new card...).
	func reset(start: int) -> void:
		quality = mini(start, ceiling)
		frame_time = 0.0
		_slow = 0.0
		_ok = 0.0
		_wait = settle
		_since_raise = INF

	## Ignores the next [member settle] seconds (a Look switch hitches while it loads).
	func hold() -> void:
		_wait = settle
		_slow = 0.0

	## Takes one frame of [param delta] seconds. Returns true when [member quality] changed.
	func update(delta: float) -> bool:
		if delta <= 0.0:
			return false
		_since_raise += delta
		if _wait > 0.0:
			_wait -= delta
			frame_time = delta
			return false
		frame_time = delta if frame_time <= 0.0 else lerpf(frame_time, delta, 0.1)
		var budget := 1.0 / maxf(target_fps, 1.0)
		if frame_time > budget * 1.2:
			_slow += delta
			_ok = 0.0
			if _slow >= drop_after and quality > MDSPipelineAsset.Quality.LOW:
				if _since_raise < 10.0:
					raise_after = minf(raise_after * 2.0, 64.0) # the last try up was too much
				_change(quality - 1)
				return true
		else:
			_slow = 0.0
			if frame_time <= budget * 1.05:
				_ok += delta
				if _ok >= raise_after and quality < ceiling:
					_change(quality + 1)
					_since_raise = 0.0
					return true
		return false

	func _change(to: int) -> void:
		quality = to
		_slow = 0.0
		_ok = 0.0
		_wait = settle
		frame_time = 0.0
