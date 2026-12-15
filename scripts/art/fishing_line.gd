class_name FishingLine
extends Control
## A thin line from the rod tip to the bobber that sags when slack.

var from := Vector2.ZERO
var to := Vector2.ZERO
## 1 = lazy sag, 0 = pulled tight.
var slack := 1.0
var color := Color(1, 1, 1, 0.55)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var mid := (from + to) * 0.5
	var sag := Vector2(0.0, 90.0 * slack)
	var c1 := from.lerp(mid, 0.6) + sag
	var c2 := to.lerp(mid, 0.4) + sag * 0.5
	var pts := PackedVector2Array()
	for i in range(25):
		pts.append(from.bezier_interpolate(c1, c2, to, float(i) / 24.0))
	draw_polyline(pts, color, 1.5, true)
