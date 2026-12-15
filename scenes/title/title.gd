extends Control
## Title screen over the live pond scenery.


func _ready() -> void:
	var back := Scenery.new()
	back.spot_id = "pond"
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var front := SceneryFront.new()
	front.spot_id = "pond"
	front.rod_visible = false
	add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := UI.vshade(Color(0.03, 0.06, 0.1, 0.45), Color(0.03, 0.06, 0.1, 0.0))
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = 520.0

	var vbox := UI.screen_vbox(self, 48)
	vbox.add_child(UI.gap(120))
	vbox.add_child(UI.title("Gone Fishing", 96))
	vbox.add_child(UI.label("a cozy bank-fishing game", 30, Color(1, 1, 1, 0.92)))
	vbox.add_child(UI.spacer())
	vbox.add_child(UI.button("Go Fishing", _goto.bind("res://scenes/map/spot_map.tscn"), 40))
	vbox.add_child(UI.button("Journal", _goto.bind("res://scenes/journal/journal.tscn"), 32, &"SecondaryButton"))
	vbox.add_child(UI.gap(40))


func _goto(path: String) -> void:
	Fade.go(path)
