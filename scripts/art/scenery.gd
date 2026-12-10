class_name Scenery
extends Control
## Procedural placeholder scenery for the fishing screen: sky, treeline, water,
## shore, and a few spot-specific touches (lily pads, reeds, pier lamps).
## Colors follow the in-game time of day. Replace with real art later.

const SHORE_HEIGHT := 180.0
const RIPPLE_LIFE := 1.2

const PALETTE := {
	"dawn": {"sky": Color(0.95, 0.70, 0.55), "trees": Color(0.18, 0.25, 0.22),
		"deep": Color(0.30, 0.38, 0.55), "shallow": Color(0.55, 0.55, 0.65)},
	"day": {"sky": Color(0.55, 0.78, 0.95), "trees": Color(0.16, 0.36, 0.18),
		"deep": Color(0.10, 0.36, 0.55), "shallow": Color(0.25, 0.58, 0.70)},
	"dusk": {"sky": Color(0.90, 0.50, 0.40), "trees": Color(0.12, 0.15, 0.15),
		"deep": Color(0.25, 0.20, 0.40), "shallow": Color(0.55, 0.38, 0.48)},
	"night": {"sky": Color(0.04, 0.05, 0.12), "trees": Color(0.02, 0.04, 0.05),
		"deep": Color(0.03, 0.05, 0.14), "shallow": Color(0.08, 0.12, 0.25)},
}
const LIGHT := {"dawn": 0.85, "day": 1.0, "dusk": 0.7, "night": 0.4}

## Set before adding to the tree.
var spot_id := "pond"

var _t := 0.0
var _ripples: Array = []  # each: [Vector2 position, float age]
var _stars: Array[Vector2] = []
var _glints: Array[Vector3] = []  # x, y (0..1), speed
var _features: Array[Vector3] = []  # spot decorations, 0..1 coords + size
var _tree_heights := PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot_id)
	for i in range(40):
		_stars.append(Vector2(rng.randf(), rng.randf()))
	for i in range(14):
		_glints.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)))
	for i in range(8):
		_features.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	for i in range(25):
		_tree_heights.append(rng.randf())


func _process(delta: float) -> void:
	_t += delta
	for r: Array in _ripples:
		r[1] = float(r[1]) + delta
	_ripples = _ripples.filter(func(r): return float(r[1]) < RIPPLE_LIFE)
	queue_redraw()


## Spawns an expanding ring on the water.
func splash(pos: Vector2) -> void:
	_ripples.append([pos, 0.0])


func water_bottom() -> float:
	return size.y - SHORE_HEIGHT


func _draw() -> void:
	var w := size.x
	var h := size.y
	var tod := GameState.time_of_day()
	var pal: Dictionary = PALETTE[tod]
	var light: float = LIGHT[tod]
	var dark := 1.0 - light
	var water_top := h * 0.12
	var water_bot := h - SHORE_HEIGHT
	var lamps_on := tod == "dusk" or tod == "night"

	# Sky and stars
	draw_rect(Rect2(0.0, 0.0, w, water_top + 14.0), pal["sky"])
	if tod == "night":
		for s: Vector2 in _stars:
			draw_circle(Vector2(s.x * w, s.y * water_top), 1.5, Color(1, 1, 1, 0.7))

	# Water in bands, darker far away
	var deep: Color = pal["deep"]
	var shallow: Color = pal["shallow"]
	var bands := 12
	for i in range(bands):
		var y0 := lerpf(water_top, water_bot, float(i) / float(bands))
		var y1 := lerpf(water_top, water_bot, float(i + 1) / float(bands))
		draw_rect(Rect2(0.0, y0, w, y1 - y0 + 1.0), deep.lerp(shallow, float(i) / float(bands - 1)))

	# Far treeline
	var trees := PackedVector2Array()
	trees.append(Vector2(0.0, water_top + 14.0))
	var n_trees := _tree_heights.size()
	for i in range(n_trees):
		var x := w * float(i) / float(n_trees - 1)
		trees.append(Vector2(x, water_top - 8.0 - _tree_heights[i] * 36.0))
	trees.append(Vector2(w, water_top + 14.0))
	draw_colored_polygon(trees, pal["trees"])

	# Spot decorations on the water
	if spot_id == "pond":
		for p: Vector3 in _features:
			var c := Vector2(p.x * w, lerpf(water_top + 90.0, water_bot - 60.0, p.y))
			draw_set_transform(c, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 16.0 + p.z * 12.0, Color(0.22, 0.50, 0.22).darkened(dark))
			if p.z > 0.7:
				draw_circle(Vector2(4.0, -3.0), 6.0, Color(0.95, 0.6, 0.75).darkened(dark))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif spot_id == "pier":
		for x: float in [w * 0.3, w * 0.7]:
			draw_rect(Rect2(x - 7.0, water_bot - 40.0, 14.0, 44.0), Color(0.30, 0.22, 0.14).darkened(dark))
		if lamps_on:
			for lx: float in [w * 0.15, w * 0.85]:
				draw_set_transform(Vector2(lx, water_bot - 150.0), 0.0, Vector2(1.0, 0.55))
				for k in range(5):
					draw_circle(Vector2.ZERO, 50.0 + float(k) * 30.0, Color(1.0, 0.9, 0.55, 0.06))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Sun glints drifting across the water
	for g: Vector3 in _glints:
		var gx := fposmod(g.x * w + _t * g.z * 16.0, w + 40.0) - 20.0
		var gy := lerpf(water_top + 30.0, water_bot - 20.0, g.y)
		draw_line(Vector2(gx, gy), Vector2(gx + 14.0 + g.z * 10.0, gy), Color(1, 1, 1, 0.08 + 0.12 * light), 2.0)

	# Ripples (flattened circles)
	for r: Array in _ripples:
		var pos: Vector2 = r[0]
		var age: float = r[1]
		var a := clampf(1.0 - age / RIPPLE_LIFE, 0.0, 1.0)
		draw_set_transform(pos, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 10.0 + age * 45.0, 0.0, TAU, 40, Color(1, 1, 1, 0.55 * a), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Reeds stand in front of the water at the lake
	if spot_id == "lake":
		var reed := Color(0.30, 0.42, 0.18).darkened(dark)
		for i in range(_features.size()):
			var p: Vector3 = _features[i]
			var base_x := (p.x * 0.16 if i % 2 == 0 else 0.84 + p.x * 0.16) * w
			for k in range(4):
				var bx := base_x + float(k) * 7.0
				var tip := Vector2(bx + sin(_t * 1.5 + float(i + k)) * 4.0, water_bot - 70.0 - p.z * 60.0 - float(k) * 6.0)
				draw_line(Vector2(bx, water_bot + 6.0), tip, reed, 3.0)
				if k == 1:
					draw_line(tip + Vector2(0, 6), tip + Vector2(0, 22), Color(0.40, 0.26, 0.14).darkened(dark), 6.0)

	# Shore: wooden pier deck, or dirt bank with grass
	if spot_id == "pier":
		draw_rect(Rect2(0.0, water_bot, w, SHORE_HEIGHT), Color(0.48, 0.35, 0.22).darkened(dark))
		var y := water_bot + 6.0
		while y < h:
			draw_line(Vector2(0.0, y), Vector2(w, y), Color(0.30, 0.20, 0.12).darkened(dark), 3.0)
			y += 34.0
		for lx: float in [w * 0.15, w * 0.85]:
			draw_rect(Rect2(lx - 4.0, water_bot - 165.0, 8.0, 175.0), Color(0.2, 0.2, 0.22))
			var bulb := Color(1.0, 0.92, 0.6) if lamps_on else Color(0.6, 0.6, 0.6)
			draw_circle(Vector2(lx, water_bot - 168.0), 11.0, bulb)
	else:
		draw_rect(Rect2(0.0, water_bot, w, SHORE_HEIGHT), Color(0.36, 0.28, 0.17).darkened(dark))
		var grass := PackedVector2Array()
		grass.append(Vector2(0.0, water_bot + 30.0))
		var n := 36
		for i in range(n + 1):
			var x := w * float(i) / float(n)
			grass.append(Vector2(x, water_bot + (-8.0 if i % 2 == 0 else 6.0)))
		grass.append(Vector2(w, water_bot + 30.0))
		draw_colored_polygon(grass, Color(0.27, 0.48, 0.20).darkened(dark))
