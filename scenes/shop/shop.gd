extends Control
## Tackle shop: bait packs and rods. Scrolls on small screens.


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	UI.background(self, Color(0.30, 0.22, 0.14))
	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.label("Tackle Shop", 60))
	vbox.add_child(UI.label("You have $%d" % GameState.money, 34))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)

	# Bait
	list.add_child(UI.label("Bait", 40))
	for id in GameState.baits:
		var b: Dictionary = GameState.baits[id]
		var text := "%s x%d  —  $%d   (have %d)" % [b["name"], int(b["pack"]), int(b["price"]), GameState.bait_count(id)]
		var btn := UI.button(text, _buy_bait.bind(id), 28)
		btn.disabled = GameState.money < int(b["price"])
		list.add_child(btn)

	# Safety valve so nobody gets stuck broke with no bait.
	if GameState.total_bait() == 0 and GameState.money < 5:
		list.add_child(UI.button("Dig for worms (free, +3)", _dig))

	# Rods
	list.add_child(UI.label("Rods", 40))
	for id in GameState.rods:
		var r: Dictionary = GameState.rods[id]
		var status: String
		if id == GameState.current_rod:
			status = "equipped"
		elif GameState.owns_rod(id):
			status = "tap to equip"
		else:
			status = "$%d" % int(r["price"])
		var text := "%s  —  %s\n%s" % [r["name"], status, r["blurb"]]
		var btn := UI.button(text, _buy_rod.bind(id), 26)
		btn.custom_minimum_size = Vector2(0, 110)
		btn.disabled = id == GameState.current_rod \
			or (not GameState.owns_rod(id) and GameState.money < int(r["price"]))
		list.add_child(btn)

	vbox.add_child(UI.button("Back", _goto.bind("res://scenes/map/spot_map.tscn")))


func _buy_bait(bait_id: String) -> void:
	if GameState.buy_bait(bait_id):
		Sfx.play("coin")
		_build()


func _buy_rod(rod_id: String) -> void:
	var was_owned := GameState.owns_rod(rod_id)
	if GameState.buy_rod(rod_id):
		if not was_owned:
			Sfx.play("coin")
		_build()


func _dig() -> void:
	GameState.dig_worms()
	_build()


func _goto(path: String) -> void:
	get_tree().change_scene_to_file(path)
