class_name FishArt
extends Control
## A fish picture. Uses assets/art/fish/<id>.png if present, otherwise draws a
## simple placeholder from the species' "color" and "shape" in species.json.

var species_id := ""


func _init(id: String = "", min_size: Vector2 = Vector2(300, 140)) -> void:
	species_id = id
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if species_id == "" or not GameState.species.has(species_id):
		return
	var tex := Art.fish_texture(species_id)
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		return

	var s: Dictionary = GameState.species[species_id]
	var col := Color.html(str(s.get("color", "#6b7f4a")))
	var shape := str(s.get("shape", "normal"))
	var k: float = {"round": 0.8, "normal": 0.55, "long": 0.3}.get(shape, 0.55)
	var w := size.x
	var h := size.y
	var cx := w * 0.44
	var cy := h * 0.5
	var rx := w * 0.38
	var ry := h * 0.5 * k
	var tail_h := h * 0.3 * maxf(k, 0.5)

	# Tail and dorsal fin first so the body overlaps their bases.
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + rx * 0.85, cy),
		Vector2(w - 4.0, cy - tail_h),
		Vector2(w - 4.0, cy + tail_h),
	]), col.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - rx * 0.4, cy - ry * 0.8),
		Vector2(cx + rx * 0.1, cy - ry * 1.35),
		Vector2(cx + rx * 0.55, cy - ry * 0.7),
	]), col.darkened(0.25))

	draw_colored_polygon(Art.ellipse(Vector2(cx, cy), rx, ry), col)
	draw_colored_polygon(Art.ellipse(Vector2(cx, cy + ry * 0.4), rx * 0.8, ry * 0.45), col.lightened(0.35))

	if shape == "round":
		# Faint vertical bars, sunfish-style.
		for i in range(5):
			var x := cx - rx * 0.5 + rx * 0.25 * float(i)
			draw_line(Vector2(x, cy - ry * 0.7), Vector2(x, cy + ry * 0.5), col.darkened(0.3), 3.0)

	var eye := Vector2(cx - rx * 0.7, cy - ry * 0.25)
	draw_circle(eye, maxf(4.0, h * 0.05), Color.WHITE)
	draw_circle(eye, maxf(2.0, h * 0.025), Color.BLACK)

	if species_id == "channel_catfish":
		var mouth := Vector2(cx - rx * 0.95, cy + ry * 0.1)
		for d in [-0.3, 0.2, 0.6]:
			var dy: float = d
			draw_line(mouth, mouth + Vector2(-w * 0.08, ry * dy + ry * 0.4), Color(0.2, 0.2, 0.2), 2.0)
