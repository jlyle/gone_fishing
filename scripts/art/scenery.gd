class_name Scenery
extends Control
## Back layer of a fishing spot: sky, sun/moon, hills, treeline, water,
## reflections, lily pads, lamp light on the water, ripples and fish shadows.
## Colors blend smoothly through the day using data/scenery.json.
## The bank, rod, lamps and fireflies are drawn by SceneryFront on top.

## [minute of day, palette name]. Colors blend between neighbours.
const KEYS := [
	[0.0, "night"], [300.0, "night"], [390.0, "dawn"], [540.0, "day"],
	[990.0, "day"], [1110.0, "dusk"], [1230.0, "night"], [1440.0, "night"],
]
const COLOR_KEYS := ["sky_top", "sky_low", "far", "near", "water_far", "water_near", "tint"]
const PADS := [Vector2(0.15, 0.55), Vector2(0.8, 0.42), Vector2(0.62, 0.78), Vector2(0.3, 0.86), Vector2(0.9, 0.7)]
const RIPPLE_LIFE := 1.2

static var _pal_cache: Dictionary = {}

## Set before adding to the tree.
var spot_id := "pond"
## Optional fish shadow under the water (set by the fishing screen).
var shadow_pos := Vector2.ZERO
var shadow_alpha := 0.0

var _t := 0.0
var _ripples: Array = []  # each: [Vector2 position, float age]
var _stars: Array[Vector3] = []
var _glints: Array[Vector3] = []
var _far_tex: Texture2D
var _near_tex: Texture2D
var _pad_tex: Array[Texture2D] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_far_tex = load("res://assets/art/scenery/far_hills.png")
	_near_tex = load("res://assets/art/scenery/near_trees.png")
	_pad_tex = [load("res://assets/art/props/lilypad_0.png"), load("res://assets/art/props/lilypad_1.png")]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot_id)
	for i in range(70):
		_stars.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	for i in range(26):
		_glints.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)))


func _process(delta: float) -> void:
	_t += delta
	for r: Array in _ripples:
		r[1] = float(r[1]) + delta
	_ripples = _ripples.filter(func(r): return float(r[1]) < RIPPLE_LIFE)
	queue_redraw()


## Spawns an expanding ring on the water.
func splash(pos: Vector2) -> void:
	_ripples.append([pos, 0.0])


# --- Shared layout and palette ---------------------------------------------

## Screen positions for a spot at a given view size.
static func layout(spot: String, view: Vector2) -> Dictionary:
	var lay: Dictionary = GameState.scenery["layout"]
	var sp: Dictionary = GameState.scenery["spots"][spot]
	var s := view.x / 720.0
	var fg_h := float(lay["fg_h"]) * s
	var fg_y := view.y - fg_h
	return {
		"scale": s,
		"horizon": view.y * float(lay["horizon"]),
		"fg_y": fg_y,
		"fg_h": fg_h,
		"shore_y": fg_y + float(sp["bank_top"]) * s,
		"rod_tip": Vector2(view.x * 0.86, fg_y + 40.0 * s),
	}


## Current colors, blended by the in-game clock. Also "glint", "night", "dusk" (0..1).
static func palette_now() -> Dictionary:
	var m := GameState.game_minutes
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in range(KEYS.size() - 1):
		if m >= float(KEYS[i][0]) and m <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var span := float(b[0]) - float(a[0])
	var t := 0.0 if span <= 0.0 else (m - float(a[0])) / span
	t = smoothstep(0.0, 1.0, t)
	var pa := _palette(str(a[1]))
	var pb := _palette(str(b[1]))
	var out := {}
	for k in COLOR_KEYS:
		var ca: Color = pa[k]
		var cb: Color = pb[k]
		out[k] = ca.lerp(cb, t)
	out["glint"] = lerpf(float(pa["glint"]), float(pb["glint"]), t)
	out["night"] = lerpf(1.0 if str(a[1]) == "night" else 0.0, 1.0 if str(b[1]) == "night" else 0.0, t)
	out["dusk"] = lerpf(1.0 if str(a[1]) == "dusk" else 0.0, 1.0 if str(b[1]) == "dusk" else 0.0, t)
	return out


static func _palette(tod: String) -> Dictionary:
	if _pal_cache.has(tod):
		return _pal_cache[tod]
	var raw: Dictionary = GameState.scenery["palette"][tod]
	var p := {}
	for k in raw:
		var v: Variant = raw[k]
		if v is String:
			p[k] = Color.html(v)
		else:
			p[k] = float(v)
	_pal_cache[tod] = p
	return p


## Sun or moon position. z: 0 = none, 1 = sun, 2 = moon.
static func celestial(view: Vector2, horizon: float) -> Vector3:
	var m := GameState.game_minutes
	if m >= 330.0 and m <= 1230.0:
		var t := (m - 330.0) / 900.0
		return Vector3(lerpf(view.x * 0.12, view.x * 0.88, t), horizon + 10.0 - sin(PI * t) * horizon * 0.55, 1.0)
	var mt := fposmod(m - 1170.0, 1440.0) / 660.0
	if mt <= 1.0:
		return Vector3(lerpf(view.x * 0.12, view.x * 0.88, mt), horizon + 10.0 - sin(PI * mt) * horizon * 0.55, 2.0)
	return Vector3.ZERO


# --- Drawing ---------------------------------------------------------------

func _draw() -> void:
	var w := size.x
	var h := size.y
	var L := layout(spot_id, size)
	var s: float = L["scale"]
	var horizon: float = L["horizon"]
	var shore: float = L["shore_y"]
	var p := palette_now()
	var night: float = p["night"]
	var sky_top: Color = p["sky_top"]
	var sky_low: Color = p["sky_low"]
	var near_col: Color = p["near"]
	var tint: Color = p["tint"]
	var glint: float = p["glint"]

	# Sky and stars
	Art.vgrad(self, Rect2(0.0, 0.0, w, horizon + 2.0), sky_top, sky_low)
	if night > 0.01:
		for st: Vector3 in _stars:
			var tw := 0.6 + 0.4 * sin(_t * 2.0 + st.z * 20.0)
			draw_circle(Vector2(st.x * w, st.y * horizon * 0.9), 0.6 + st.z * 1.2, Color(1, 1, 1, night * tw * 0.85))

	# Sun or moon
	var body := celestial(size, horizon)
	var body_pos := Vector2(body.x, body.y)
	var col_color := Color(1.0, 0.95, 0.8)
	if body.z == 1.0:
		var high := clampf((horizon - body.y) / (horizon * 0.55), 0.0, 1.0)
		var sun := Color(1.0, 0.7, 0.45).lerp(Color(1.0, 0.98, 0.85), high)
		col_color = sun
		Art.glow(self, body_pos, 120.0 * s, sun, 0.45)
		draw_circle(body_pos, 26.0 * s, sun)
	elif body.z == 2.0:
		var sky_at := sky_top.lerp(sky_low, clampf(body.y / horizon, 0.0, 1.0))
		col_color = Color(0.95, 0.95, 1.0)
		Art.glow(self, body_pos, 70.0 * s, Color(0.8, 0.85, 1.0), 0.25)
		draw_circle(body_pos, 20.0 * s, Color(0.97, 0.95, 0.85))
		draw_circle(body_pos + Vector2(9, -6) * s, 18.0 * s, sky_at)

	# Distant hills, haze, treeline
	var far_h := 150.0 * s
	var near_h := 110.0 * s
	draw_texture_rect(_far_tex, Rect2(0.0, horizon - far_h + 6.0 * s, w, far_h), false, p["far"])
	Art.vgrad(self, Rect2(0.0, horizon - 60.0 * s, w, 60.0 * s), Color(sky_low, 0.0), Color(sky_low, 0.55))
	draw_texture_rect(_near_tex, Rect2(0.0, horizon - near_h + 4.0 * s, w, near_h), false, near_col)

	# Water, with the treeline reflected
	Art.vgrad(self, Rect2(0.0, horizon, w, h - horizon), p["water_far"], p["water_near"])
	draw_set_transform(Vector2(0.0, horizon + 2.0), 0.0, Vector2(1.0, -0.6))
	draw_texture_rect(_near_tex, Rect2(0.0, -near_h, w, near_h), false, Color(near_col, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Shimmering column under the sun or moon
	if body.z > 0.0:
		var strength := 0.3 if body.z == 1.0 else 0.22
		for i in range(22):
			var f := float(i) / 22.0
			var y := horizon + 8.0 * s + f * f * 420.0 * s
			var cw := (60.0 - 40.0 * f) * s * (0.6 + 0.5 * sin(_t * 1.7 + float(i) * 2.3))
			var cx := body.x + sin(_t * 1.1 + float(i)) * 10.0 * s
			draw_rect(Rect2(cx - cw * 0.5, y, cw, (2.0 + 2.0 * f) * s), Color(col_color, strength * (1.0 - f)))

	# Drifting glints
	for g: Vector3 in _glints:
		var gx := fposmod(g.x * w + _t * g.z * 12.0, w + 40.0) - 20.0
		var gy := lerpf(horizon + 30.0 * s, shore - 20.0 * s, g.y)
		var a := (0.1 + 0.15 * glint) * (0.5 + 0.5 * sin(_t * 1.5 + g.x * 30.0))
		draw_rect(Rect2(gx, gy, (10.0 + 16.0 * g.z) * s, 2.0 * s), Color(1, 1, 1, a))
	draw_rect(Rect2(0.0, horizon, w, 2.0), Color(1, 1, 1, 0.25))

	# Fish shadow sneaking up on the bait
	if shadow_alpha > 0.01:
		draw_set_transform(shadow_pos, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 34.0 * s, Color(0.02, 0.05, 0.08, 0.28 * shadow_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Lily pads bobbing gently
	var sp: Dictionary = GameState.scenery["spots"][spot_id]
	if bool(sp.get("lily_pads", false)):
		for i in range(PADS.size()):
			var pd: Vector2 = PADS[i]
			var py := horizon + (shore - horizon) * pd.y + sin(_t * 0.8 + float(i)) * 2.0 * s
			var sc := (0.5 + 0.6 * pd.y) * s
			draw_texture_rect(_pad_tex[i % 2], Rect2(w * pd.x - 60.0 * sc, py - 35.0 * sc, 120.0 * sc, 70.0 * sc), false, tint)

	# Warm lamp light on the water
	var lamps := maxf(night, float(p["dusk"]) * 0.8)
	if lamps > 0.01:
		for lamp: Array in sp.get("lamps", []):
			var center := Vector2(float(lamp[0]) * s, float(L["fg_y"]) + (float(sp["bank_top"]) - 40.0) * s)
			draw_set_transform(center, 0.0, Vector2(1.0, 0.4))
			Art.glow(self, Vector2.ZERO, 200.0 * s, Color(1.0, 0.85, 0.5), 0.35 * lamps)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Ripples (flattened circles)
	for r: Array in _ripples:
		var pos: Vector2 = r[0]
		var age: float = r[1]
		var fade := clampf(1.0 - age / RIPPLE_LIFE, 0.0, 1.0)
		draw_set_transform(pos, 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, (10.0 + age * 45.0) * s, 0.0, TAU, 40, Color(1, 1, 1, 0.55 * fade), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
