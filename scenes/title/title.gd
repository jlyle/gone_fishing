extends Control
## Title screen.


func _ready() -> void:
	UI.background(self, Color(0.12, 0.28, 0.36))
	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.spacer())
	vbox.add_child(UI.label("Gone Fishing", 84))
	vbox.add_child(UI.label("a cozy bank-fishing game", 30))
	vbox.add_child(UI.spacer())
	vbox.add_child(UI.button("Go Fishing", _goto.bind("res://scenes/map/spot_map.tscn"), 42))
	vbox.add_child(UI.button("Journal", _goto.bind("res://scenes/journal/journal.tscn")))
	vbox.add_child(UI.spacer())


func _goto(path: String) -> void:
	get_tree().change_scene_to_file(path)
