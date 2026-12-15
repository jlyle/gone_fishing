extends Control
## Spot picker: picture cards for each spot over the current spot's scenery.

var _info: Label
var _list: VBoxContainer


func _ready() -> void:
	var back := Scenery.new()
	back.spot_id = GameState.current_spot
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.background(self, Color(0.04, 0.07, 0.1, 0.45))

	var vbox := UI.screen_vbox(self)
	vbox.add_child(UI.title("Where to?", 60))
	_info = UI.label("", 26, Color(1, 1, 1, 0.9), true)
	vbox.add_child(_info)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 22)
	scroll.add_child(_list)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)
	for entry in [["Shop", "res://scenes/shop/shop.tscn"],
			["Journal", "res://scenes/journal/journal.tscn"],
			["Home", "res://scenes/title/title.tscn"]]:
		var b := UI.button(str(entry[0]), _goto.bind(str(entry[1])), 28, &"SecondaryButton")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

	_build_cards()


func _process(_delta: float) -> void:
	_info.text = "$ %d   ·   %s" % [GameState.money, GameState.clock_text()]


func _build_cards() -> void:
	for c in _list.get_children():
		c.queue_free()
	for id in GameState.spots:
		_list.add_child(_spot_card(str(id)))


func _spot_card(id: String) -> Button:
	var spot: Dictionary = GameState.spots[id]
	var unlocked := GameState.unlocked_spots.has(id)
	var price := int(spot["price"])

	var b := Button.new()
	b.theme_type_variation = &"CardButton"
	b.custom_minimum_size = Vector2(0, 320)
	b.pressed.connect(_on_card.bind(id))
	if not unlocked and GameState.money < price:
		b.disabled = true

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14.0
	box.offset_top = 14.0
	box.offset_right = -14.0
	box.offset_bottom = -12.0

	var pic := TextureRect.new()
	pic.texture = load("res://assets/art/ui/spot_%s.png" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		pic.modulate = Color(0.5, 0.5, 0.55)
	box.add_child(pic)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var name_label := UI.label(str(spot["name"]), 28, UITheme.INK, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var tag_text := "Fish here  ›" if unlocked else "Unlock  $%d" % price
	var tag := UI.label(tag_text, 24, UITheme.TEAL if unlocked else UITheme.ORANGE_DARK, true)
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF  # wrapping in a row squeezes it to one letter wide
	row.add_child(tag)
	return b


func _on_card(spot_id: String) -> void:
	if GameState.unlocked_spots.has(spot_id):
		GameState.current_spot = spot_id
		GameState.save_game()
		Fade.go("res://scenes/fishing/fishing.tscn")
	elif GameState.unlock_spot(spot_id):
		Sfx.play("coin")
		_build_cards()


func _goto(path: String) -> void:
	Fade.go(path)
