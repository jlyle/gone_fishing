class_name FishArt
extends Control
## A fish picture from assets/art/fish/<id>.png, kept at its 2:1 shape and
## centered in the box. Falls back to a simple drawn fish if the PNG is missing.

var species_id := ""


func _init(id: String = "", min_size: Vector2 = Vector2(300, 150)) -> void:
	species_id = id
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if species_id == "" or not GameState.species.has(species_id):
		return
	var tex := Art.fish_texture(species_id)
	if tex != null:
		var tw := minf(size.x, size.y * 2.0)
		var th := tw * 0.5
		draw_texture_rect(tex, Rect2((size.x - tw) * 0.5, (size.y - th) * 0.5, tw, th), false)
		return
	# Fallback: simple ellipse fish
	var s: Dictionary = GameState.species[species_id]
	var col := Color.html(str(s.get("color", "#6b7f4a")))
	var c := Vector2(size.x * 0.44, size.y * 0.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(size.x * 0.78, c.y), Vector2(size.x - 4.0, c.y - size.y * 0.3),
		Vector2(size.x - 4.0, c.y + size.y * 0.3)]), col.darkened(0.2))
	draw_colored_polygon(Art.ellipse(c, size.x * 0.38, size.y * 0.3), col)
	draw_circle(c - Vector2(size.x * 0.26, size.y * 0.06), 5.0, Color.WHITE)
