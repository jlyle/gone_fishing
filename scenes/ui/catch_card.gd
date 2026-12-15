class_name CatchCard
extends Control
## Pop-up shown when a fish is landed. Logs it in the journal,
## then lets the player keep (sell) or release it.

signal closed(kept: bool)

var _value := 0
var _card: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # don't let taps reach the water


func show_catch(species_id: String, size_cm: float) -> void:
	var data: Dictionary = GameState.species[species_id]
	var is_new := not GameState.journal.has(species_id)
	var is_record := GameState.record_catch(species_id, size_cm)
	_value = GameState.sell_value(species_id, size_cm)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(640, 0)
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_card.add_child(vbox)

	if is_new:
		vbox.add_child(UI.label("NEW SPECIES!", 24, UITheme.ORANGE_DARK, true))
	elif is_record:
		vbox.add_child(UI.label("NEW PERSONAL BEST!", 24, UITheme.ORANGE_DARK, true))
	else:
		vbox.add_child(UI.label("Nice catch", 24, UITheme.TEAL, true))

	var art := FishArt.new(species_id, Vector2(520, 260))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(art)
	vbox.add_child(UI.label(str(data["name"]), 48, UITheme.INK, true))
	vbox.add_child(UI.label("%.1f cm  ·  %.1f in" % [size_cm, size_cm / 2.54], 30, UITheme.TEAL, true))
	vbox.add_child(UI.label(str(data["blurb"]), 24, Color(UITheme.INK, 0.7)))

	# Weekly tournament
	var tour := GameState.tournament_catch(species_id, size_cm, GameState.time_of_day())
	if bool(tour["counted"]):
		var t := GameState.tournament()
		var line := "%s: %s" % [t["title"], GameState.tournament_progress_text()]
		vbox.add_child(UI.label(line, 22, UITheme.TEAL, true))
		if bool(tour["new_tier"]):
			var medal: String = GameState.tier_names[int(tour["tier"]) - 1]
			vbox.add_child(UI.label("%s medal!  +$%d" % [medal, int(tour["prize"])], 28, UITheme.ORANGE_DARK, true))
			Sfx.play("coin")
	vbox.add_child(UI.gap(8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)
	# Releasing builds a lucky streak (see GameState.add_luck)
	var release := UI.button("Release  +luck", _on_release, 28, &"SecondaryButton")
	release.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(release)
	var keep := UI.button("Keep  $%d" % _value, _on_keep, 30)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(keep)

	# Gentle pop-in
	modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)


func _on_keep() -> void:
	GameState.add_money(_value)
	Sfx.play("coin")
	closed.emit(true)
	queue_free()


func _on_release() -> void:
	GameState.add_luck()
	Sfx.play("plop")
	closed.emit(false)
	queue_free()
