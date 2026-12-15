extends Control
## Tackle shop: bait packs and rods, as rows with a price button.

var _money: Label
var _list: VBoxContainer


func _ready() -> void:
	UI.paper(self)
	var vbox := UI.screen_vbox(self)
	var head := UI.label("Tackle Shop", 56, UITheme.INK, true)
	vbox.add_child(head)
	_money = UI.label("", 28, UITheme.ORANGE_DARK, true)
	vbox.add_child(_money)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)

	vbox.add_child(UI.button("Back", _back, 30, &"SecondaryButton"))
	_build()


func _build() -> void:
	_money.text = "You have $ %d" % GameState.money
	for c in _list.get_children():
		c.queue_free()

	_list.add_child(_section("Bait"))
	for id in GameState.baits:
		var b: Dictionary = GameState.baits[id]
		var price := int(b["price"])
		_list.add_child(_row(
			"%s  ×%d" % [b["name"], int(b["pack"])],
			"You have %d" % GameState.bait_count(str(id)),
			"$%d" % price, _buy_bait.bind(str(id)), GameState.money >= price))

	# Safety valve so nobody gets stuck broke with no bait.
	if GameState.total_bait() == 0 and GameState.money < 5:
		_list.add_child(_row("Dig for worms", "Free · +3 nightcrawlers", "Dig", _dig, true))

	_list.add_child(_section("Rods"))
	for id in GameState.rods:
		var r: Dictionary = GameState.rods[id]
		var price := int(r["price"])
		var label: String
		var enabled := true
		if id == GameState.current_rod:
			label = "In use"
			enabled = false
		elif GameState.owns_rod(str(id)):
			label = "Use"
		else:
			label = "$%d" % price
			enabled = GameState.money >= price
		_list.add_child(_row(str(r["name"]), str(r["blurb"]), label, _buy_rod.bind(str(id)), enabled))


func _section(text: String) -> Label:
	var l := UI.label(text, 34, UITheme.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _row(title: String, subtitle: String, button_text: String, on_press: Callable, enabled: bool) -> PanelContainer:
	var p := UI.panel(&"RowPanel")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var t := UI.label(title, 28, UITheme.INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var s := UI.label(subtitle, 21, Color(UITheme.INK, 0.65))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(s)
	var b := UI.button(button_text, on_press, 26)
	b.custom_minimum_size = Vector2(150, 80)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	h.add_child(b)
	return p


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


func _back() -> void:
	Fade.go("res://scenes/map/spot_map.tscn")
