@tool
class_name MDSLookOverride
extends Resource
## A few settings of a Look to change, without making a whole new Look: a warmer tint in a
## clearing, thicker fog in a marsh, a darker ambient at night. Only the settings it lists change
## (like ticking "override" on a Unity Volume); the rest stay the running Look's.
##
## [member values] maps a key to a value. A key is [code]"<pass class>/<property>"[/code] for a
## pass's setting ([code]"MDSGradePass/tint"[/code], [code]"MDSBloomPass/intensity"[/code]) or
## [code]"look/<property>"[/code] for the Look's own ([code]"look/fog_color"[/code],
## [code]"look/ambient_level"[/code]). An [MDSLookVolume], [method MDSPipeline.set_override] or a
## room's look_override blends it in by a weight: numbers, colors and vectors blend smoothly;
## on/off settings, choices and textures switch at half weight, except the grade's LUT, which
## fades through [member MDSGradePass.lut_b].

@export var values: Dictionary = {}

## Sets one value. [param pass_class]: a pass class name ("MDSGradePass") or "look".
func set_value(pass_class: String, property: String, value: Variant) -> MDSLookOverride:
	values["%s/%s" % [pass_class, property]] = value
	return self

func get_value(key: String, default: Variant = null) -> Variant:
	return values.get(key, default)

## The keys it changes.
func get_keys() -> PackedStringArray:
	return PackedStringArray(values.keys())

## Problems with [param look]: keys whose pass the Look hasn't, or whose property doesn't exist.
func get_problems(look: MDSPipelineAsset) -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in values:
		var parts := key.split("/", true, 1)
		if parts.size() != 2:
			out.append("%s: a key is \"<pass class>/<property>\" or \"look/<property>\"" % key)
			continue
		if parts[0] == "look":
			if not _has_property(look, parts[1]):
				out.append("%s: a Look has no such setting" % key)
			continue
		var found := false
		for p in look.passes:
			if p and p.pass_name() == parts[0]:
				found = true
				if not _has_property(p, parts[1]):
					out.append("%s: %s has no such setting" % [key, parts[0]])
				break
		if not found:
			out.append("%s: the Look has no %s (ignored)" % [key, parts[0]])
	return out

static func _has_property(o: Object, prop: String) -> bool:
	for d in o.get_property_list():
		if d["name"] == prop:
			return true
	return false

## The objects [param key] changes in [param look]: the Look, or every pass of the class.
static func targets(look: MDSPipelineAsset, key: String) -> Array:
	var parts := key.split("/", true, 1)
	if parts.size() != 2:
		return []
	if parts[0] == "look":
		return [look]
	var out: Array = []
	for p in look.passes:
		if p and p.pass_name() == parts[0]:
			out.append(p)
	return out

## The property name of [param key].
static func property_of(key: String) -> String:
	var parts := key.split("/", true, 1)
	return parts[1] if parts.size() == 2 else ""

## True when [param prop] of [param o] is a choice (an enum or flags): it switches rather than
## blends.
static func is_choice(o: Object, prop: String) -> bool:
	for d in o.get_property_list():
		if d["name"] == prop:
			return d["hint"] in [PROPERTY_HINT_ENUM, PROPERTY_HINT_FLAGS, PROPERTY_HINT_LAYERS_2D_RENDER] or d["type"] == TYPE_BOOL
	return false

## [param a] blended toward [param b] by [param w] (0..1): numbers, colors and vectors smoothly,
## whole numbers rounded, anything else (and [param switch]: a choice) switching at 0.5.
static func blend(a: Variant, b: Variant, w: float, switch := false) -> Variant:
	w = clampf(w, 0.0, 1.0)
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	if switch:
		return b if w >= 0.5 else a
	match typeof(a):
		TYPE_FLOAT:
			if typeof(b) in [TYPE_FLOAT, TYPE_INT]:
				return lerpf(a, float(b), w)
		TYPE_INT:
			if typeof(b) in [TYPE_FLOAT, TYPE_INT]:
				return roundi(lerpf(float(a), float(b), w))
		TYPE_COLOR:
			if b is Color:
				return (a as Color).lerp(b, w)
		TYPE_VECTOR2:
			if b is Vector2:
				return (a as Vector2).lerp(b, w)
		TYPE_VECTOR3:
			if b is Vector3:
				return (a as Vector3).lerp(b, w)
		TYPE_VECTOR4:
			if b is Vector4:
				return (a as Vector4).lerp(b, w)
	return b if w >= 0.5 else a
