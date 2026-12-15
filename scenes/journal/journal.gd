extends Control
## Species journal: a two-column grid of fish cards. Uncaught fish are silhouettes.


func _ready() -> void:
	UI.paper(self)
	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.label("Journal", 56, UITheme.INK, true))
	var caught := GameState.journal.size()
	vbox.add_child(UI.label("%d of %d species caught" % [caught, GameState.species.size()], 26, UITheme.TEAL, true))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid)

	for id in GameState.species:
		grid.add_child(_card(str(id)))

	vbox.add_child(UI.button("Back", _back, 30, &"SecondaryButton"))


func _card(id: String) -> PanelContainer:
	var s: Dictionary = GameState.species[id]
	var caught := GameState.journal.has(id)
	var p := UI.panel(&"RowPanel")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)

	var art := FishArt.new(id, Vector2(250, 125))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not caught:
		art.modulate = Color(0.12, 0.16, 0.2, 0.35)  # silhouette until caught
	v.add_child(art)

	if caught:
		var e: Dictionary = GameState.journal[id]
		var best := float(e["best_cm"])
		v.add_child(UI.label(str(s["name"]), 24, UITheme.INK, true))
		v.add_child(UI.label("Best %.1f cm · %.1f in" % [best, best / 2.54], 19, UITheme.TEAL, true))
		v.add_child(UI.label("Caught %d" % int(e["count"]), 19, Color(UITheme.INK, 0.6)))
	else:
		v.add_child(UI.label("???", 24, Color(UITheme.INK, 0.5), true))
		v.add_child(UI.label("Not caught yet", 19, Color(UITheme.INK, 0.5)))
	return p


func _back() -> void:
	Fade.go("res://scenes/map/spot_map.tscn")
