extends Control
## Tackle shop: buy bait packs.
## TODO: rods (raise tension limit), bobbers, lures.


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	UI.background(self, Color(0.30, 0.22, 0.14))
	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.label("Tackle Shop", 60))
	vbox.add_child(UI.label("You have $%d" % GameState.money, 34))

	for id in GameState.baits:
		var b: Dictionary = GameState.baits[id]
		var text := "%s x%d  —  $%d   (have %d)" % [b["name"], int(b["pack"]), int(b["price"]), GameState.bait_count(id)]
		var btn := UI.button(text, _buy.bind(id), 30)
		btn.disabled = GameState.money < int(b["price"])
		vbox.add_child(btn)

	# Safety valve so nobody gets stuck broke with no bait.
	if GameState.total_bait() == 0 and GameState.money < 5:
		vbox.add_child(UI.button("Dig for worms (free, +3)", _dig))

	vbox.add_child(UI.spacer())
	vbox.add_child(UI.button("Back", _goto.bind("res://scenes/map/spot_map.tscn")))


func _buy(bait_id: String) -> void:
	if GameState.buy_bait(bait_id):
		_build()


func _dig() -> void:
	GameState.dig_worms()
	_build()


func _goto(path: String) -> void:
	get_tree().change_scene_to_file(path)
