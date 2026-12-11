@tool
class_name MDSExposurePass
extends MDSRenderPass
## Eye adaptation: measures how bright the picture is (the centre counts most) and brings the
## exposure toward [member key] over time, like eyes getting used to a dark cave or the light
## outside. The picture is unchanged here: the [MDSGradePass] after it multiplies its own
## exposure by the adapted one (its [member MDSGradePass.auto_exposure]). Shares "exposure"
## (1 x 1; r = the multiplier).

## The average brightness it aims for (0.18 photographic middle grey; higher: brighter).
@export_range(0.02, 1.0) var key: float = 0.18
## Added to the measured exposure, in stops (+1: twice as bright).
@export_range(-4.0, 4.0) var compensation: float = 0.0
## The darkest it adapts to, in stops (-1: half the light at most).
@export_range(-6.0, 0.0) var min_ev: float = -1.0
## The brightest, in stops (1.5: 2.8 times at most). Keep it low to keep dark places dark.
@export_range(0.0, 6.0) var max_ev: float = 1.5
## How fast it brightens going into the dark (per second; eyes are slow at this).
@export_range(0.05, 20.0) var speed_up: float = 1.0
## How fast it darkens going into the light.
@export_range(0.05, 20.0) var speed_down: float = 3.0
## How much the centre of the screen counts over the edges (0 all the same).
@export_range(0.0, 1.0) var center_weight: float = 0.5
## Starts again from the new room's own exposure when the player changes room (no slow fade
## across a door). [method MDSPipeline.room_changed] calls [method reset_adaptation].
@export var reset_on_room_change := false

const GRID := 64

var _grid: Array[RID] = [] ## 64, 32, ..., 1
var _state: RID
var _reset := true

func _get_kernels() -> Dictionary:
	var dir := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/"
	return {&"measure": dir + "lum_measure.glsl", &"reduce": dir + "lum_reduce.glsl",
		&"adapt": dir + "exposure_adapt.glsl"}

func publishes() -> PackedStringArray:
	return PackedStringArray(["exposure"])

## The next frame takes the measured exposure at once instead of adapting toward it.
func reset_adaptation() -> void:
	_reset = true

## The exposure, in stops, that average luminance [param lum] asks for (what the shader does).
func target_ev(lum: float) -> float:
	return clampf(log(key / maxf(lum, 1e-4)) / log(2.0) + compensation, min_ev, max_ev)

## One step of adaptation from [param current] stops toward [param target] over [param dt]
## seconds (what the shader does).
func adapt(current: float, target: float, dt: float) -> float:
	var speed := speed_up if target > current else speed_down
	return current + (target - current) * (1.0 - exp(-dt * speed))

func on_resize(ctx: MDSRenderContext) -> void:
	if not _grid.is_empty():
		return # its size doesn't depend on the screen's
	var s := GRID
	while s >= 1:
		_grid.append(ctx.make_texture(Vector2i(s, s), RenderingDevice.DATA_FORMAT_R16G16_SFLOAT))
		s /= 2
	_state = ctx.make_texture(Vector2i.ONE)
	ctx.rd.texture_clear(_state, Color(1, 0, 0, 0), 0, 1, 0, 1)
	_reset = true

func execute(ctx: MDSRenderContext) -> void:
	ctx.copy(ctx.src, ctx.dst) # the picture is unchanged
	if _grid.is_empty():
		return
	dispatch(ctx, &"measure", [u_tex(0, ctx, ctx.src), u_img(1, _grid[0])],
		PackedFloat32Array([GRID, GRID, center_weight, 0.0]), Vector2i(GRID, GRID))
	var s := GRID / 2
	for i in range(1, _grid.size()):
		dispatch(ctx, &"reduce", [u_tex(0, ctx, _grid[i - 1]), u_img(1, _grid[i])],
			PackedFloat32Array([s, s, 0.0, 0.0]), Vector2i(s, s))
		s /= 2
	dispatch(ctx, &"adapt", [u_tex(0, ctx, _grid[_grid.size() - 1]), u_img(1, _state)],
		PackedFloat32Array([key, compensation, min_ev, max_ev, speed_up, speed_down,
			ctx.delta, 1.0 if _reset else 0.0]), Vector2i.ONE)
	_reset = false
	ctx.shared[&"exposure"] = _state

func cleanup(ctx: MDSRenderContext) -> void:
	for t in _grid:
		ctx.trash(t)
	_grid.clear()
	ctx.trash(_state)
	_state = RID()
	super.cleanup(ctx)
