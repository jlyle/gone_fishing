class_name Art
extends RefCounted
## Art lookup: real files first, procedural placeholders otherwise.
## To replace a fish, drop a PNG at res://assets/art/fish/<species_id>.png
## (e.g. bluegill.png). It's drawn facing left, stretched to the art box.


static func fish_texture(species_id: String) -> Texture2D:
	var path := "res://assets/art/fish/%s.png" % species_id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func ellipse(center: Vector2, rx: float, ry: float, points: int = 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(points):
		var a := TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
