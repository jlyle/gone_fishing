extends Control
## Spot picker: fish an unlocked spot or buy a new one.

var _info: Label


func _ready() -> void:
	_build()


func _process(_delta: float) -> void:
	if _info:
		_info.text = "$%d    %s (%s)" % [GameState.money, GameState.clock_text(), GameState.time_of_day()]


func _build() -> void:
	for c in get_children():
		c.queue_free()
	UI.background(self, Color(0.16, 0.30, 0.20))
	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.label("Where to?", 60))
	_info = UI.label("", 30)
	vbox.add_child(_info)

	for id in GameState.spots:
		var spot: Dictionary = GameState.spots[id]
		if GameState.unlocked_spots.has(id):
			vbox.add_child(UI.button(str(spot["name"]), _go_fish.bind(id)))
		else:
			var text := "%s  —  unlock $%d" % [spot["name"], int(spot["price"])]
			vbox.add_child(UI.button(text, _unlock.bind(id)))

	vbox.add_child(UI.spacer())
	vbox.add_child(UI.button("Tackle Shop", _goto.bind("res://scenes/shop/shop.tscn")))
	vbox.add_child(UI.button("Journal", _goto.bind("res://scenes/journal/journal.tscn")))
	vbox.add_child(UI.button("Title", _goto.bind("res://scenes/title/title.tscn")))


func _go_fish(spot_id: String) -> void:
	GameState.current_spot = spot_id
	GameState.save_game()
	_goto("res://scenes/fishing/fishing.tscn")


func _unlock(spot_id: String) -> void:
	if GameState.unlock_spot(spot_id):
		_build()


func _goto(path: String) -> void:
	get_tree().change_scene_to_file(path)
