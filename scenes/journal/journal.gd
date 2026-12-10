extends Control
## Species journal: the long-term collection goal.


func _ready() -> void:
	UI.background(self, Color(0.85, 0.80, 0.66))
	var vbox := UI.screen_vbox(self)
	var caught := GameState.journal.size()
	var title := UI.label("Journal  %d / %d" % [caught, GameState.species.size()], 52)
	title.add_theme_color_override("font_color", Color(0.2, 0.15, 0.1))
	vbox.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)

	for id in GameState.species:
		var s: Dictionary = GameState.species[id]
		var text: String
		if GameState.journal.has(id):
			var e: Dictionary = GameState.journal[id]
			var best := float(e["best_cm"])
			text = "%s\nCaught %d   •   Best %.1f cm (%.1f in)\n%s" % [
				s["name"], int(e["count"]), best, best / 2.54, s["blurb"]]
		else:
			text = "???\nNot caught yet"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		list.add_child(row)
		var art := FishArt.new(id, Vector2(150, 70))
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not GameState.journal.has(id):
			art.modulate = Color(0, 0, 0, 0.55)  # silhouette until caught
		row.add_child(art)
		var l := UI.label(text, 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color(0.2, 0.15, 0.1))
		row.add_child(l)
		list.add_child(HSeparator.new())

	vbox.add_child(UI.button("Back", _back))


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/map/spot_map.tscn")
