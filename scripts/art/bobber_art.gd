class_name BobberArt
extends Control
## The bobber, floating with its lower half under the water.
## The node is a 28x28 box; its center sits on the waterline.

const TEX := preload("res://assets/art/props/bobber.png")
const SCALE := 0.6

var tint := Color.WHITE


func _init() -> void:
	size = Vector2(28, 28)
	pivot_offset = Vector2(14, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := Vector2(14, 14)
	draw_set_transform(c + Vector2(0, 1), 0.0, Vector2(1.0, 0.35))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Texture waterline is at y=50 of 80; only draw what's above the water.
	var dest := Rect2(c.x - 32.0 * SCALE, c.y - 50.0 * SCALE, 64.0 * SCALE, 56.0 * SCALE)
	draw_texture_rect_region(TEX, dest, Rect2(0, 0, 64, 56), tint)
