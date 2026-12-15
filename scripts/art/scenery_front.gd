class_name SceneryFront
extends Control
## Front layer of a fishing spot: the bank or pier, the rod, lamp glow and
## fireflies. Drawn above the bobber and line.

## Set before adding to the tree.
var spot_id := "pond"
var rod_visible := true
## 0 = straight, 1 = bent hard (set while reeling).
var rod_bend := 0.0

var _t := 0.0
var _fg_tex: Texture2D
var _flies: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp: Dictionary = GameState.scenery["spots"][spot_id]
	_fg_tex = load("res://assets/art/scenery/" + str(sp["fg"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot_id) + 7
	for i in range(14):
		_flies.append(Vector3(rng.randf(), rng.randf(), rng.randf()))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func rod_tip() -> Vector2:
	var L := Scenery.layout(spot_id, size)
	var tip: Vector2 = L["rod_tip"]
	return tip + Vector2(-24.0, 60.0) * rod_bend * float(L["scale"])


func _draw() -> void:
	var w := size.x
	var h := size.y
	var L := Scenery.layout(spot_id, size)
	var s: float = L["scale"]
	var fg_y: float = L["fg_y"]
	var shore: float = L["shore_y"]
	var p := Scenery.palette_now()
	var tint: Color = p["tint"]

	draw_texture_rect(_fg_tex, Rect2(0.0, fg_y, w, float(L["fg_h"])), false, tint)

	if rod_visible:
		var butt := Vector2(w + 20.0 * s, h + 20.0 * s)
		var tip := rod_tip()
		var ctrl := butt.lerp(tip, 0.6) + Vector2(10.0, -40.0) * rod_bend * s
		var pts := PackedVector2Array()
		for i in range(17):
			var t := float(i) / 16.0
			pts.append(butt.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t))
		draw_polyline(pts, Color(0.22, 0.16, 0.12) * tint, 7.0 * s, true)
		var grip_end := butt.lerp(tip, 0.18)
		draw_line(butt, grip_end, Color(0.12, 0.1, 0.08) * tint, 14.0 * s, true)
		draw_circle(butt.lerp(tip, 0.2) + Vector2(-12.0, 6.0) * s, 13.0 * s, Color(0.34, 0.36, 0.4) * tint)
		draw_circle(butt.lerp(tip, 0.2) + Vector2(-12.0, 6.0) * s, 5.0 * s, Color(0.6, 0.62, 0.66) * tint)

	var night: float = p["night"]
	var lamps := maxf(night, float(p["dusk"]) * 0.8)
	if lamps <= 0.02:
		return

	var sp: Dictionary = GameState.scenery["spots"][spot_id]
	for lamp: Array in sp.get("lamps", []):
		var pos := Vector2(float(lamp[0]) * s, fg_y + float(lamp[1]) * s)
		Art.glow(self, pos, 70.0 * s, Color(1.0, 0.85, 0.5), 0.6 * lamps)
		Art.glow(self, pos, 18.0 * s, Color(1.0, 0.95, 0.8), 0.9 * lamps, 5)

	if spot_id != "pier":
		for f: Vector3 in _flies:
			var x := f.x * w + sin(_t * 0.7 + f.z * 10.0) * 30.0 * s
			var y := lerpf(shore - 260.0 * s, shore + 120.0 * s, f.y) + sin(_t * 1.1 + f.z * 7.0) * 20.0 * s
			var blink := clampf(sin(_t * 2.0 + f.z * 30.0) * 0.5 + 0.5, 0.0, 1.0)
			var a := lamps * blink
			Art.glow(self, Vector2(x, y), 12.0 * s, Color(0.85, 1.0, 0.5), 0.55 * a, 5)
			draw_circle(Vector2(x, y), 2.0 * s, Color(1, 1, 0.8, a))
