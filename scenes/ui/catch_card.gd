class_name CatchCard
extends Control
## Pop-up shown when a fish is landed. Logs it in the journal,
## then lets the player keep (sell) or release it.

signal closed(kept: bool)

var _value := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # don't let taps reach the water


func show_catch(species_id: String, size_cm: float) -> void:
	var data: Dictionary = GameState.species[species_id]
	var is_new := not GameState.journal.has(species_id)
	var is_record := GameState.record_catch(species_id, size_cm)
	_value = GameState.sell_value(species_id, size_cm)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	if is_new:
		vbox.add_child(UI.label("NEW SPECIES!", 30))
	var art := FishArt.new(species_id, Vector2(380, 170))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(art)
	vbox.add_child(UI.label(str(data["name"]), 52))
	vbox.add_child(UI.label("%.1f cm  (%.1f in)" % [size_cm, size_cm / 2.54], 36))
	if is_record and not is_new:
		vbox.add_child(UI.label("New personal best!", 30))
	vbox.add_child(UI.label(str(data["blurb"]), 26))
	vbox.add_child(UI.button("Keep  —  sell for $%d" % _value, _on_keep))
	# TODO: give release a reward (reputation, lucky streak, etc.)
	vbox.add_child(UI.button("Release", _on_release))


func _on_keep() -> void:
	GameState.add_money(_value)
	Sfx.play("coin")
	closed.emit(true)
	queue_free()


func _on_release() -> void:
	Sfx.play("plop")
	closed.emit(false)
	queue_free()
