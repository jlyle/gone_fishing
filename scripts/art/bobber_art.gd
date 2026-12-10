class_name BobberArt
extends Control
## Placeholder red-and-white bobber, 28x28, drawn in code.


func _init() -> void:
	size = Vector2(28, 28)
	pivot_offset = Vector2(14, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(14, 14)
	draw_line(c + Vector2(0, -11), c + Vector2(0, -22), Color(0.15, 0.15, 0.15), 2.0)
	draw_circle(c, 12.0, Color(0.96, 0.96, 0.92))
	var top := PackedVector2Array()
	for i in range(17):
		var a := PI + PI * float(i) / 16.0
		top.append(c + Vector2(cos(a), sin(a)) * 12.0)
	draw_colored_polygon(top, Color(0.88, 0.12, 0.10))
